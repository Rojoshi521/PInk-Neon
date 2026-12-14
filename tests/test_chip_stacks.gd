extends SceneTree
## Godot --headless --path . --fixed-fps 60 --script res://tests/test_chip_stacks.gd
var run
var checks := 0
var failures := 0
var world: Node2D
var p


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, note: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(note)


func _five(id: String) -> void:
	run.add_chips([id, id, id, id, id])


func _catalog() -> void:
	var normal := 0
	var corrupted := 0
	for c in run.ChipDB.CHIPS:
		run.new_run()
		var id: String = c.id
		if c.color == "corrupted":
			corrupted += 1
			run.add_chips([id, id])
			_check(run.copies(id) == 1 and not run.can_take(id), id + " duplicate in one batch")
			run.exchange_chips([id])
			run.add_chip(id)
			_check(not run.has(id) and not run.can_take(id), id + " returned after sale")
			run.new_run()
			_check(run.can_take(id), id + " should be available next run")
			continue
		normal += 1
		var prev := ""
		for n in range(1, 6):
			var offer: Dictionary = run.chip_details(id, true)
			_check(offer.stack == n and run.can_take(id), id + " invalid offer")
			run.add_chip(id)
			var card: Dictionary = run.chip_details(id)
			_check(run.copies(id) == n and run.count(c.color) == n and run.chip_ids() == [id], id + " stack count")
			_check(card.stack == n and card.desc != prev and "{" not in card.desc, id + " missing copy effect")
			prev = card.desc
			if id != "capacitor" and not id in run.PASSIVE_CHIPS:
				_check(offer.desc == card.desc, id + " preview mismatch")
			if c.has("value"):
				_check(is_equal_approx(run.power(id), run.ChipDB.power(c, n)), id + " wrong scaling")
			for stat in c.mods:
				var extra: float = run.Synergies.SYNERGIES[c.color].mods[0].get(stat, 0.0) if n >= 3 else 0.0
				_check(is_equal_approx(run.add(stat), n * c.mods[stat] + extra), id + " modifier or synergy")
			_fit(offer)
		run.add_chip(id)
		_check(run.chips.size() == 5 and not run.can_take(id), id + " accepted copy six")
		_check(id not in run.roll_chips(70), id + " capped chip still in stock")
		_check(run.exchange_chips([id]) and run.copies(id) == 4 and id in run.roll_chips(70), id + " partial sale")
	_check(normal == 60 and corrupted == 10, "Every chip should have been tested")


func _fit(card: Dictionary) -> void:
	var bounds := ThemeDB.fallback_font.get_multiline_string_size(card.desc, HORIZONTAL_ALIGNMENT_CENTER, 290, 20)
	_check(bounds.y <= 104, "Text overflow " + card.name + " " + card.desc)


func _transactions() -> void:
	run.new_run()
	run.add_chips(["wanted", "gunsmith", "gunsmith", "wanted", "high_roller"])
	_check(not run.exchange_chips(["gunsmith", "gunsmith"], "wanted") and run.copies("gunsmith") == 2,
			"Rejected corrupted exchange spent chips")
	_check(not run.exchange_chips(["gunsmith", "gunsmith", "gunsmith"], "marksman"), "Missing inputs accepted")
	_check(run.exchange_chips(["wanted", "high_roller"], "black_heart"), "Corrupted fusion")
	_check(not run.can_take("wanted") and not run.can_take("high_roller"), "Fused corrupted chips reentered pool")
	_five("gunsmith")
	_five("marksman")
	run.add_chips(["double_tap", "double_tap"])
	_check(run.tier("red") == 4 and run.count("red") == 12 and run.chip_ids().size() == 4, "Onslaught with duplicates")
	run.exchange_chips(["double_tap"])
	_check(run.tier("red") == 3 and run.count("red") == 11, "Selling below Ascension")
	run.new_run()
	for c in run.ChipDB.CHIPS:
		_five(c.id)
	run.exchange_chips(["runner", "dash", "runner", "wanted"])
	var draw: Array = run.chest_offers(1)
	_check(draw.size() == 2 and "runner" in draw and "dash" in draw, "High Roller should draw distinct owned stacks")
	run.add_chips(draw)
	_check(run.chest_offers() == ["runner"], "Only one eligible ID should yield one reward")
	run.add_chip("runner")
	_check(run.chest_offers().is_empty(), "All stacks full")


func _passives() -> void:
	for hero in run.CHARACTERS:
		run.new_run()
		run.character = hero
		for i in 3:
			var passive: String = run.CHARACTERS[hero].passives[i]
			var chip: String = run.PASSIVE_CHIPS[i]
			var base: Array = run.PASSIVE_UPGRADES[passive]
			for n in range(1, 6):
				_fit(run.chip_details(chip, true))
				run.add_chip(chip)
				if passive == "freeze_frame":
					_check(run.passive_value(passive) == maxi(1, 3 - n) and run.flash_cooldown(n) == mini(8, 10 - n),
							"Freeze Frame needs a target and must keep improving")
				else:
					_check(is_equal_approx(run.passive_value(passive), base[0] + n * (base[1] - base[0])), passive)
	run.character = "protagonist"


func _abilities() -> void:
	var ab = p.abilities
	run.add_chip("capacitor", 0)
	run.add_chip("capacitor", 2)
	run.add_chip("capacitor", 0)
	_check(ab.charges[0] == 3 and ab.max_charges(2) == 2 and ab.max_charges(4) == 1, "Independent targets")
	run.exchange_chips(["capacitor"])
	_check(ab.charges[0] == 2 and ab.charges[2] == 2, "Remove newest target only")
	run.exchange_chips(["capacitor", "capacitor"])
	_five("capacitor")
	_check(ab.max_charges(0) == 6 and ab.charges[0] == 6 and ab.max_charges(2) == 1, "Stack a single target")
	run.new_run()
	var base: float = ab.length(0)
	ab.charges[0] = 0
	ab.cd_left[0] = base / 2.0
	_five("overclock")
	_check(is_equal_approx(ab.length(0), base * .4) and is_equal_approx(ab.cd_left[0], base * .2), "Overclock progress")
	var equip: float = ab.length(4)
	_five("technician")
	run.add_chip("power_trip")
	_check(is_equal_approx(ab.length(4), equip * .25 / 1.75), "Stacked equipment cooldown")
	run.new_run()
	_five("stem_cells")
	p.health = 10
	ab.refresh()
	ab.use(2)
	var healed: float = 10 + p.max_health * .15 * 1.15
	_check(is_equal_approx(p.health, healed), "Stem Cells and green Minor")
	ab.use(3)
	_check(is_equal_approx(p.health, healed), "Extra Stem Cells bypassed shared cooldown")


func _player_effects() -> void:
	run.new_run()
	_five("first_impression")
	p.onslaught_time = 1.0
	var w: String = "pistol"
	p.ammo[w] = p.mag_size(w)
	_check(p._magazine_shot(w) == 3.5 and p._magazine_shot(w) == 1.0, "Unlimited ammo repeated first shot")
	p.onslaught_time = 0.0
	_check(p._magazine_shot(w) == 1.0, "Leaving Onslaught repeated first shot")
	p.ammo[w] = p.mag_size(w)
	_check(p._magazine_shot(w) == 3.5, "New magazine missing first shot")
	_five("ricochet")
	_five("double_tap")
	_five("kinetic_recovery")
	_check(run.power("ricochet") == .75 and run.power("double_tap") == .25 and is_equal_approx(run.power("kinetic_recovery"), 1.0 - pow(.65, 5)), "Trigger probabilities")
	_five("strafe")
	_five("combat_roll")
	_check(is_zero_approx(run.power("strafe")) and is_equal_approx(run.power("combat_roll"), .9), "Movement limits")
	run.new_run()
	_five("cold_storage")
	p.shield = p.max_shield()
	p.reserves.tick(p, 5)
	p.reserves.tick(p, 5)
	_check(p.reserves.stored == 75, "Storage must have a finite cap")
	run.exchange_chips(["cold_storage"])
	_check(p.reserves.stored == 60, "Sold reserve was kept")
	_five("circuit_breaker")
	p.shield = 0
	_check(p.reserves.on_damage(p, 10) == 0, "First break")
	p.restore_shield(p.max_shield() * .59)
	p.shield = 0
	_check(p.reserves.on_damage(p, 10) == 10, "Rearmed early")
	p.restore_shield(p.max_shield() * .60)
	p.shield = 0
	_check(p.reserves.on_damage(p, 10) == 0, "Did not rearm at 60%")
	run.new_run()
	_five("jumpstart")
	p.surge_shield_time = 0.0
	p._since_hit = 0
	p.shield = 0
	p._update_run(.49, false)
	_check(p.shield == 0, "Shield delay disappeared")
	p._update_run(.02, false)
	_check(p.shield > 0, "Expected half-second shield delay")
	run.new_run()
	_five("symbiosis")
	run.add_chip("black_heart")
	p.shield = 0
	p.health = 10
	p.restore_shield(10)
	_check(is_equal_approx(p.health, 15.75), "Stacked healing, green Minor and Black Heart")
	run.new_run()
	_five("momentum")
	_five("harvest")
	var enemy := Elite.new()
	p.on_kill(enemy, {})
	_check(run.harvest_health == 50 and is_equal_approx(p.weapon_damage_mult(), 1.3), "Harvest and Momentum")
	for i in 10:
		p.on_kill(enemy,{})
	_check(run.harvest_health == 180, "Harvest clamps partial gain at five copies")
	run.new_run()
	run.add_chip("harvest")
	for i in 12:
		p.on_kill(enemy,{})
	_check(run.harvest_health == 100, "Harvest resets and caps at one copy")
	enemy.free()


class Elite extends Node2D:
	var is_elite := true


func _run() -> void:
	run = root.get_node("Run")
	_catalog()
	_transactions()
	_passives()
	run.new_run()
	run.augments = ["spectral_pulse", "blink", "mirror_field", "shield_surge"]
	world = Node2D.new()
	root.add_child(world)
	current_scene = world
	p = load("res://scenes/player.tscn").instantiate()
	world.add_child(p)
	p.set_physics_process(false)
	p.abilities.set_physics_process(false)
	_abilities()
	_player_effects()
	world.free()
	print("Stacking: %d checks, %d failures" % [checks, failures])
	quit(1 if failures or checks < 1900 else 0)
