extends Node2D
## Innate traits live with the player, independent of chip tiers and ability slots.
const AimCone = preload("res://scripts/aim_cone.gd")
const Explosion = preload("res://scripts/effects/explosion.gd")
const FX = preload("res://scripts/effects/passive_fx.gd")
const DUEL_RADIUS := 500.0
const FOCUS_CAP := 5.0
const FRAME_TIME := 0.5
const SHADOW_CD := 8.0
const COMBO_CD := 5.0

@onready var p = get_parent()
var hero := ""
var last_weapon := ""
var quickdraw := 0.0
var encore := 0.0
var marks := {}                     # Enemy ID -> {weapon, remaining}. Empty weapon is cooling down.
var focus := {}                     # Seconds in the cone, tracked independently per target.
var flash_cd := 0.0
var hits := 0
var step_used := false
var lone := false
var was_lit := false
var shadow := 0.0
var shadow_cd := 0.0


func reset() -> void:
	hero = Run.character
	last_weapon = p.weapon()
	quickdraw = 0.0
	encore = 0.0
	marks.clear()
	focus.clear()
	flash_cd = 0.0
	hits = 0
	step_used = false
	lone = false
	was_lit = p.in_light
	shadow = 0.0
	shadow_cd = 0.0
	z_as_relative = false
	z_index = 25
	queue_redraw()


func tick(delta: float) -> void:
	match hero:
		"protagonist":
			quickdraw = maxf(0, quickdraw - delta)
			encore = maxf(0, encore - delta)
			if not marks.is_empty():
				queue_redraw()
			for key in marks.keys():
				marks[key].remaining -= delta
				if marks[key].remaining <= 0 or not is_instance_id_valid(key) or instance_from_id(key).dead:
					marks.erase(key)
		"photographer":
			flash_cd = maxf(0, flash_cd - delta)
		"volt":
			shadow_cd = maxf(0, shadow_cd - delta)
			shadow = maxf(0, shadow - delta)
			if was_lit and not p.in_light and shadow_cd <= 0:
				shadow = Run.passive_value("shadow_walker")
				shadow_cd = SHADOW_CD
				FX.afterimage(p, Color("#bcf33d"))
			was_lit = p.in_light
			var nearby := 0
			for foe in get_tree().get_nodes_in_group("npc"):
				if _hostile(foe) and p.global_position.distance_squared_to(foe.global_position) <= DUEL_RADIUS * DUEL_RADIUS:
					nearby += 1
					if nearby > 1:
						break
			lone = nearby == 1


func _hostile(foe: Node) -> bool:
	return not foe.dead and foe.get("_hijacked") != true and foe.get("_hidden") != true


# Passing through the unarmed slot counts only if the next gun is different.
func draw_weapon(w: String) -> void:
	if hero != "protagonist" or w.is_empty():
		return
	if last_weapon != "" and last_weapon != w:
		quickdraw = 2.0
	last_weapon = w


func elimination() -> void:
	if hero != "protagonist":
		return
	var drawn: String = p.weapon() if p.weapon() != "" else last_weapon
	if drawn.is_empty():
		return
	var stowed := "rifle" if drawn == "pistol" else "pistol"
	var capacity: int = p.mag_size(stowed)
	if p.ammo[stowed] < capacity:
		var refill := roundi(capacity * Run.passive_value("encore") / 100.0)
		p.ammo[stowed] = mini(capacity, p.ammo[stowed] + maxi(1, refill))
		encore = .55


func focus_percent(seconds: float) -> float:
	return minf(25.0, seconds * Run.passive_value("perfect_focus"))


# Resolve before armor. Only original gun hits carry the weapon key. Bursts,
# echoes and crescents can earn eliminations but never generate another combo.
func resolve_hit(foe: Node, damage: float, info: Dictionary) -> float:
	if p.dead:
		return damage
	if quickdraw > 0:
		damage *= 1.0 + Run.passive_value("quickdraw") / 100.0
	if lone:
		damage *= 1.0 + Run.passive_value("lone_wolf") / 100.0
	if not info.has("weapon"):
		return damage
	if hero == "protagonist":
		_combo(foe, info.weapon)
	elif hero == "photographer":
		var bonus := focus_percent(focus.get(foe, 0.0)) / 100.0
		if not info.get("crit", false) and info.get("crit_margin", 1.0) < bonus:
			info.crit = true
			damage *= p.crit_multiplier * Run.mult("crit_dmg")
		hits += 1
		if hits == 5:
			hits = 0
			FX.afterimage(foe, Color("#ffb634"))
			var echo := {"player": true, "kind": "echo"}
			var repeat_damage := damage * Run.passive_value("double_exposure") / 100.0
			get_tree().create_timer(.15, false, true).timeout.connect(_echo.bind(foe, repeat_damage, echo))
	return damage


func _combo(foe: Node, w: String) -> void:
	queue_redraw()
	var key := foe.get_instance_id()
	if marks.has(key):
		var last: String = marks[key].weapon
		if last.is_empty():
			return
		if last != w:
			marks[key] = {"weapon": "", "remaining": COMBO_CD}
			Explosion.blast(p.get_parent(), foe.global_position, 160.0, Run.passive_value("hot_swap") * Run.mult("dmg"),
					Color("#ff348a"), {"player": true, "kind": "hot_swap"})
			return
	marks[key] = {"weapon": w, "remaining": 3.0}


func _echo(foe: Node, damage: float, info: Dictionary) -> void:
	if hero == "photographer" and not p.dead and is_instance_valid(foe) and not foe.dead:
		foe.hit(damage, foe.global_position - Vector2(0, 100 + foe.height), Vector2.ZERO, info)


func frame_targets(delta: float) -> void:
	if hero != "photographer":
		return
	var next := {}
	var ready := []
	if p.can_shoot() and not p.dead:
		var cone := AimCone.sector(p)
		var foes := get_tree().get_nodes_in_group("npc")
		var bodies: Array[RID] = [p.get_rid()]
		for foe in foes:
			bodies.append(foe.get_rid())
		for foe in foes:
			if not _hostile(foe) or not _framed(foe, cone, bodies):
				continue
			var held := minf(FOCUS_CAP, focus.get(foe, 0.0) + delta)
			next[foe] = held
			if held >= FRAME_TIME:
				ready.append(foe)
	focus = next
	queue_redraw()
	if flash_cd > 0 or ready.size() < Run.passive_value("freeze_frame"):
		return
	flash_cd = Run.flash_cooldown(Run.copies("passive_1"))
	FX.flash(p)
	for foe in ready:
		var duration := .5 if foe.is_elite or foe.get("is_boss") == true else 1.5
		foe.frozen_time = maxf(foe.frozen_time, duration)
		FX.freeze(foe, duration)


func _framed(foe: Node, cone: Dictionary, bodies: Array[RID]) -> bool:
	var offset: Vector2 = foe.global_position - Vector2(0, foe.height + 100) - cone.origin
	var along: float = offset.dot(cone.dir)
	# Allow the edge of a character's torso to intersect the cone.
	if along <= 0 or offset.length() > cone.tail + 26 or absf(offset.cross(cone.dir)) > along * tan(cone.spread) + 26:
		return false
	var ray := PhysicsRayQueryParameters2D.create(p.global_position, foe.global_position, 1, bodies)
	return get_world_2d().direct_space_state.intersect_ray(ray).is_empty()


func dodge(incoming: Vector2) -> void:
	if hero != "volt" or step_used or incoming.is_zero_approx():
		return
	step_used = true
	FX.crescent(p, -incoming.normalized())


func _draw() -> void:
	if p.dead:
		return
	# Pink chevrons show which enemies are primed for the other weapon.
	for key in marks:
		var mark: Dictionary = marks[key]
		if not is_instance_id_valid(key) or mark.weapon == "":
			continue
		var foe = instance_from_id(key)
		var at := to_local(foe.global_position - Vector2(0, foe.height + 100))
		var pink := Color("#ff4994")
		for side in [-1, 1]:
			var x: int = side * 53
			var pts := PackedVector2Array([at + Vector2(x, -10), at + Vector2(x - side * 9, 0), at + Vector2(x, 10)])
			draw_polyline(pts, Color("#210c17"), 7, true)
			draw_polyline(pts, pink, 4, true)
		draw_rect(Rect2(at + Vector2(-28, 81), Vector2(56, 4)), Color("#210c17"))
		draw_rect(Rect2(at + Vector2(-28, 81), Vector2(56 * mark.remaining / 3, 4)), pink)
	for foe in focus:
		if not is_instance_valid(foe) or foe.dead:
			continue
		var at := to_local(foe.global_position - Vector2(0, 99 + foe.height))
		var amber := Color("#ffb634")
		for side in [-1, 1]:
			for up in [-1, 1]:
				var corner := at + Vector2(side * 45, up * 52)
				var bracket := PackedVector2Array([corner - Vector2(12 * side, 0), corner, corner - Vector2(0, 12 * up)])
				draw_polyline(bracket, Color("#2d1622"), 6, true)
				draw_polyline(bracket, amber, 3, true)
		var bars := focus_percent(focus[foe]) / 5.0
		for i in 5:
			var bar := Rect2(at + Vector2(i * 12 - 28, 51), Vector2(9, 4))
			draw_rect(bar.grow(1), Color("#2d1622"))
			draw_rect(bar, Color(amber, clampf(bars - i, .17, 1)))
