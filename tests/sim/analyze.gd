extends SceneTree
## Turns the simulated runs (tests/results/sim/*.jsonl, from sim_runs.gd) into a report:
## tests/results/sim/report.md and tests/results/sim/summary.json.
##
##   Godot --headless --path <project> --script res://tests/sim/analyze.gd
##   SIM_TAGS=base,hard   only runs with these tags (default: all)
##
## How things are compared (stalled / timed-out runs are bot failures, so they're left out of
## the comparisons and listed separately):
##   augments, equipment, weapon  chosen before the run: average rounds cleared in runs WITH it
##                                against runs WITHOUT it (Welch t-test)
##   chips                        picked during the run, so a chip only on offer late would look
##                                good just for existing: each pick is scored by the extra rounds
##                                the run lasted after it, against the average for picks made at
##                                the same round
##   map themes, cells            each round fought in that piece: how often it killed the run,
##                                against the death rate for that round number
## An outlier = |t| >= 3 (strong evidence after testing dozens of things at once); |t| >= 2 is
## shown as "leaning".

const AugDB = preload("res://scripts/run/augment_db.gd")
const EqDB = preload("res://scripts/run/equipment_db.gd")
const ChipDB = preload("res://scripts/run/chip_db.gd")
const CellDB = preload("res://scripts/map/cell_db.gd")

const DIR := "res://tests/results/sim/"
const STRONG := 3.0
const LEAN := 2.0

var lines := PackedStringArray()


func _initialize() -> void:
	var tags_env := OS.get_environment("SIM_TAGS")
	var tags := [] if tags_env == "" else Array(tags_env.split(","))
	var runs := _load(tags)
	if runs.is_empty():
		print("no runs found in ", DIR)
		quit(1)
		return
	var valid := runs.filter(func(r): return r.result == "died" or r.result == "won")
	var bad := runs.filter(func(r): return not (r.result == "died" or r.result == "won"))
	_h1("Simulated runs - balance report")
	_p("%d runs (%s). %d played to a result; %d were cut short by the bot (stalled or timed out) and are left out of the comparisons." % [runs.size(), ", ".join(_tag_counts(runs)), valid.size(), bad.size()])
	_overall(runs, valid)
	_by_tag(runs)
	_start_choice(valid, "Augments", "augments", true, func(id): return AugDB.get_aug(id).get("name", id))
	_start_choice(valid, "Equipment", "equipment", false, func(id): return _eq_name(id))
	_start_choice(valid, "Weapons", "weapon", false, func(id): return id.capitalize())
	_chips(valid)
	_maps(valid)
	_deaths(valid)
	_bot_failures(bad)
	var f := FileAccess.open(DIR + "report.md", FileAccess.WRITE)
	f.store_string("\n".join(lines) + "\n")
	f.close()
	print("report: tests/results/sim/report.md (%d runs)" % runs.size())
	quit()


func _load(tags: Array) -> Array:
	var out := []
	var d := DirAccess.open(DIR)
	if d == null:
		return out
	for fn in d.get_files():
		if not fn.ends_with(".jsonl"):
			continue
		var f := FileAccess.open(DIR + fn, FileAccess.READ)
		while not f.eof_reached():
			var line := f.get_line().strip_edges()
			if line == "":
				continue
			var r = JSON.parse_string(line)
			if r == null:
				continue
			if not tags.is_empty() and not tags.has(r.tag):
				continue
			out.append(r)
	out.sort_custom(func(a, b): return a.run < b.run)
	return out


# ---------------------------------------------------------------- sections

func _overall(runs: Array, valid: Array) -> void:
	_h2("Overall")
	var cleared := valid.map(func(r): return float(r.rounds_cleared))
	var wins := valid.filter(func(r): return r.result == "won").size()
	_p("- **Win rate (clear round 10): %.1f%%** (%d of %d)" % [100.0 * wins / maxf(valid.size(), 1), wins, valid.size()])
	_p("- Rounds cleared: average **%.2f**, median %.1f, best %d" % [_mean(cleared), _median(cleared), int(_max(cleared))])
	_p("- Average run: %.0f s of game time, %.0f kills" % [_mean(valid.map(func(r): return r.game_seconds)), _mean(valid.map(func(r): return float(r.kills)))])
	var hist := {}
	for r in valid:
		hist[int(r.rounds_cleared)] = hist.get(int(r.rounds_cleared), 0) + 1
	_p("")
	_p("| Rounds cleared | " + " | ".join(range(0, 11).map(func(k): return str(k))) + " |")
	_p("|---|" + "---|".repeat(11))
	_p("| Runs | " + " | ".join(range(0, 11).map(func(k): return str(hist.get(k, 0)))) + " |")
	# where runs end: chance of dying in each round, for runs that got there
	var reach := []
	var die := []
	for k in 11:
		reach.append(0)
		die.append(0)
	for r in valid:
		for k in range(1, mini(int(r.rounds_cleared) + 2, 11)):
			reach[k] += 1
		if r.result == "died" and int(r.round_reached) <= 10:
			die[int(r.round_reached)] += 1
	_p("")
	_p("| Round | " + " | ".join(range(1, 11).map(func(k): return str(k))) + " |")
	_p("|---|" + "---|".repeat(10))
	_p("| Reached | " + " | ".join(range(1, 11).map(func(k): return str(reach[k]))) + " |")
	_p("| Died there | " + " | ".join(range(1, 11).map(func(k): return "%d%%" % int(100.0 * die[k] / maxf(reach[k], 1)) if reach[k] > 0 else "-")) + " |")
	_p("")
	_p("Seconds per round (cleared rounds): " + ", ".join(range(1, 11).map(func(k): return _round_time(valid, k))))


func _round_time(valid: Array, k: int) -> String:
	var t := []
	for r in valid:
		if r.round_seconds.size() >= k and int(r.rounds_cleared) >= k:
			t.append(float(r.round_seconds[k - 1]))
	return "R%d %s" % [k, "-" if t.is_empty() else "%.0f" % _mean(t)]


func _by_tag(runs: Array) -> void:
	var tags := {}
	for r in runs:
		tags[r.tag] = true
	if tags.size() < 2:
		return
	_h2("By difficulty setting")
	_p("| Setting | Runs | Win rate | Avg rounds cleared | Died in round 1-3 |")
	_p("|---|---|---|---|---|")
	for t in tags:
		var v := runs.filter(func(r): return r.tag == t and (r.result == "died" or r.result == "won"))
		var w := v.filter(func(r): return r.result == "won").size()
		var early := v.filter(func(r): return r.result == "died" and int(r.round_reached) <= 3).size()
		_p("| %s | %d | %.1f%% | %.2f | %.0f%% |" % [t, v.size(), 100.0 * w / maxf(v.size(), 1), _mean(v.map(func(r): return float(r.rounds_cleared))), 100.0 * early / maxf(v.size(), 1)])


# Things chosen before the run starts: rounds cleared with it vs without it.
func _start_choice(valid: Array, title: String, key: String, is_list: bool, name_of: Callable) -> void:
	_h2(title)
	var ids := {}
	for r in valid:
		var v = r[key]
		for id in (v if is_list else [v]):
			ids[id] = true
	var rows := []
	for id in ids:
		var with := []
		var without := []
		var wins := 0
		for r in valid:
			var v = r[key]
			var has: bool = (v as Array).has(id) if is_list else v == id
			if has:
				with.append(float(r.rounds_cleared))
				if r.result == "won":
					wins += 1
			else:
				without.append(float(r.rounds_cleared))
		var t := _welch(with, without)
		rows.append({"id": id, "name": name_of.call(id), "n": with.size(), "mean": _mean(with), "diff": _mean(with) - _mean(without), "t": t, "win": 100.0 * wins / maxf(with.size(), 1)})
	rows.sort_custom(func(a, b): return a.diff > b.diff)
	_outlier_lines(rows, "rounds cleared")
	_p("")
	_p("| %s | Runs | Avg rounds cleared | vs. without | t | Win rate |" % title.trim_suffix("s"))
	_p("|---|---|---|---|---|---|")
	for row in rows:
		_p("| %s | %d | %.2f | %+.2f | %+.1f%s | %.0f%% |" % [row.name, row.n, row.mean, row.diff, row.t, _mark(row.t), row.win])


# Chips: extra rounds survived after the pick, against picks made at the same round.
func _chips(valid: Array) -> void:
	_h2("Microchips")
	_p("Each pick is scored by how many more rounds the run lasted after it, against the average for picks made after the same round (so chips aren't credited just for turning up in long runs).")
	var by_k := {}
	var picks := []
	for r in valid:
		for k in r.chips.size():
			var after := float(r.rounds_cleared) - float(k + 1)
			var extra := after + (1.0 if r.result == "won" else 0.0)
			picks.append({"id": r.chips[k], "k": k, "extra": extra})
			if not by_k.has(k):
				by_k[k] = []
			by_k[k].append(extra)
	var base := {}
	for k in by_k:
		base[k] = _mean(by_k[k])
	var res := {}
	for p in picks:
		if not res.has(p.id):
			res[p.id] = []
		res[p.id].append(p.extra - base[p.k])
	var rows := []
	for id in res:
		var v: Array = res[id]
		var sd := _sd(v)
		var t := _mean(v) / (sd / sqrt(v.size())) if v.size() >= 3 and sd > 0.0 else 0.0
		var c := ChipDB.get_chip(id)
		rows.append({"id": id, "name": "%s (%s)" % [c.get("name", id), c.get("color", "?")], "n": v.size(), "diff": _mean(v), "t": t})
	rows.sort_custom(func(a, b): return a.diff > b.diff)
	var never := []
	for c in ChipDB.CHIPS:
		if not res.has(c.id):
			never.append(c.name)
	_outlier_lines(rows, "extra rounds after picking")
	if not never.is_empty():
		_p("- Never picked in these runs: " + ", ".join(never))
	_p("")
	_p("| Chip | Picks | Extra rounds vs. expected | t |")
	_p("|---|---|---|---|")
	for row in rows:
		_p("| %s | %d | %+.2f | %+.1f%s |" % [row.name, row.n, row.diff, row.t, _mark(row.t)])
	# colours
	var col := {}
	for p in picks:
		var c: String = ChipDB.get_chip(p.id).get("color", "?")
		if not col.has(c):
			col[c] = []
		col[c].append(p.extra - base[p.k])
	_p("")
	_p("| Chip colour | Picks | Extra rounds vs. expected |")
	_p("|---|---|---|")
	for c in col:
		_p("| %s | %d | %+.2f |" % [c, col[c].size(), _mean(col[c])])


# Map themes and cells: how often the round fought in that piece killed the run.
func _maps(valid: Array) -> void:
	_h2("Maps")
	_p("Each round is fought in the newest piece. Score = how often that round killed the run, against the usual death rate for that round number (a minus is safer than usual).")
	var reach := {}
	var die := {}
	var rounds := []
	for r in valid:
		for p in r.pieces:
			var rn := int(p.round)
			var died: bool = r.result == "died" and int(r.round_reached) == rn
			reach[rn] = reach.get(rn, 0) + 1
			die[rn] = die.get(rn, 0) + (1 if died else 0)
			rounds.append({"rn": rn, "died": died, "theme": p.theme, "cells": p.cells})
	var rate := {}
	for rn in reach:
		rate[rn] = float(die[rn]) / reach[rn]
	for what in ["theme", "cell"]:
		var res := {}
		for x in rounds:
			var keys: Array = [x.theme] if what == "theme" else x.cells
			for key in keys:
				if not res.has(key):
					res[key] = []
				res[key].append((1.0 if x.died else 0.0) - rate[x.rn])
		var rows := []
		for key in res:
			var v: Array = res[key]
			var sd := _sd(v)
			var t := _mean(v) / (sd / sqrt(v.size())) if v.size() >= 5 and sd > 0.0 else 0.0
			var label: String = CellDB.THEMES[key][0] if what == "theme" else "%s (%s)" % [CellDB.get_cell(key).get("name", key), key.get_slice("/", 0)]
			rows.append({"name": label, "n": v.size(), "diff": _mean(v) * 100.0, "t": t})
		rows.sort_custom(func(a, b): return a.diff < b.diff)
		_p("")
		_p("**By %s**" % what)
		_outlier_lines(rows, "percentage points of death rate", true)
		if what == "cell":
			rows = rows.filter(func(row): return row.n >= 8)
			_p("(cells fought in at least 8 times)")
		_p("")
		_p("| %s | Rounds fought there | Death rate vs. usual | t |" % what.capitalize())
		_p("|---|---|---|---|")
		for row in rows:
			_p("| %s | %d | %+.1f pts | %+.1f%s |" % [row.name, row.n, row.diff, row.t, _mark(row.t)])


func _deaths(valid: Array) -> void:
	_h2("What was left standing when runs ended")
	var kinds := {}
	var n := 0
	for r in valid:
		if r.result != "died":
			continue
		n += 1
		for k in r.alive_at_death:
			kinds[k] = kinds.get(k, 0) + 1
	var rows := kinds.keys()
	rows.sort_custom(func(a, b): return kinds[a] > kinds[b])
	_p("| Enemy | Times alive at a death (of %d deaths) |" % n)
	_p("|---|---|")
	for k in rows:
		_p("| %s | %d |" % [k, kinds[k]])


func _bot_failures(bad: Array) -> void:
	_h2("Runs the bot couldn't finish")
	if bad.is_empty():
		_p("None.")
		return
	_p("%d runs stalled (no damage dealt for 90 s, or stuck between fights) or ran out of time. Cells in the piece where it happened (worth a look for spots where a player can get stuck or enemies can't reach):" % bad.size())
	var cells := {}
	for r in bad:
		if r.pieces.is_empty():
			continue
		for c in r.pieces[r.pieces.size() - 1].cells:
			cells[c] = cells.get(c, 0) + 1
	var keys := cells.keys()
	keys.sort_custom(func(a, b): return cells[a] > cells[b])
	_p(", ".join(keys.map(func(k): return "%s x%d" % [k, cells[k]])))


# ---------------------------------------------------------------- helpers

func _outlier_lines(rows: Array, unit: String, lower_is_better := false) -> void:
	var strong := rows.filter(func(r): return absf(r.t) >= STRONG)
	var lean := rows.filter(func(r): return absf(r.t) >= LEAN and absf(r.t) < STRONG)
	if strong.is_empty():
		_p("- No strong outliers (|t| >= %.0f)." % STRONG)
	for r in strong:
		var good: bool = (r.diff < 0.0) if lower_is_better else (r.diff > 0.0)
		_p("- **%s outlier: %s** - %+.2f %s (t %+.1f, n %d)" % ["Success" if good else "Failure", r.name, r.diff, unit, r.t, r.n])
	if not lean.is_empty():
		_p("- Leaning (|t| 2-3, worth watching): " + ", ".join(lean.map(func(r): return "%s %+.2f" % [r.name, r.diff])))


func _mark(t: float) -> String:
	if absf(t) >= STRONG:
		return " **!!**"
	if absf(t) >= LEAN:
		return " !"
	return ""


func _tag_counts(runs: Array) -> Array:
	var c := {}
	for r in runs:
		c[r.tag] = c.get(r.tag, 0) + 1
	return c.keys().map(func(k): return "%s: %d" % [k, c[k]])


func _eq_name(id: String) -> String:
	for e in EqDB.EQUIPMENT:
		if e.id == id:
			return e.name
	return id


func _welch(a: Array, b: Array) -> float:
	if a.size() < 3 or b.size() < 3:
		return 0.0
	var va := _var(a)
	var vb := _var(b)
	var se := sqrt(va / a.size() + vb / b.size())
	return (_mean(a) - _mean(b)) / se if se > 0.0 else 0.0


func _mean(a: Array) -> float:
	if a.is_empty():
		return 0.0
	var s := 0.0
	for x in a:
		s += float(x)
	return s / a.size()


func _var(a: Array) -> float:
	if a.size() < 2:
		return 0.0
	var m := _mean(a)
	var s := 0.0
	for x in a:
		s += (float(x) - m) * (float(x) - m)
	return s / (a.size() - 1)


func _sd(a: Array) -> float:
	return sqrt(_var(a))


func _median(a: Array) -> float:
	if a.is_empty():
		return 0.0
	var s := a.duplicate()
	s.sort()
	var n := s.size()
	return s[n / 2] if n % 2 == 1 else (s[n / 2 - 1] + s[n / 2]) / 2.0


func _max(a: Array) -> float:
	var m := -INF
	for x in a:
		m = maxf(m, float(x))
	return m


func _h1(t: String) -> void:
	lines.append("# " + t)
	lines.append("")


func _h2(t: String) -> void:
	lines.append("")
	lines.append("## " + t)
	lines.append("")


func _p(t: String) -> void:
	lines.append(t)
