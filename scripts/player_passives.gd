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
var primed := false
var still := 0.
var kills := 0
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
	primed = false
	still = 0.
	kills = 0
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
	shadow = 2. if Run.skill("nightfall") else 0.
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
			still = still + delta if p.velocity.length() < 10 else 0.
		"volt":
			shadow_cd = maxf(0, shadow_cd - delta)
			shadow = maxf(0, shadow - delta)
			if not p.light_immune():
				if was_lit and not p.in_light and shadow_cd <= 0:
					p.sfx.cue("shadow_walker")
					shadow = Run.passive_value("shadow_walker")
					shadow_cd = 5. if Run.skill("fade") else SHADOW_CD
					FX.afterimage(p, Color("#bcf33d"))
				was_lit = p.in_light
			var nearby := 0
			for foe in get_tree().get_nodes_in_group("npc"):
				if _hostile(foe) and p.global_position.distance_squared_to(foe.global_position) <= DUEL_RADIUS * DUEL_RADIUS:
					nearby += 1
					if nearby > 2:
						break
			var duel := nearby == 1 or (nearby == 2 and Run.skill("twin_hunt"))
			if not lone and duel:
				p.sfx.cue("lone_wolf",2.0)
			lone = duel


func _hostile(foe: Node) -> bool:
	return not foe.dead and foe.get("_hijacked") != true and foe.get("_hidden") != true and foe.get("steam_hidden") != true


# Passing through the unarmed slot counts only if the next gun is different.
func draw_weapon(w: String) -> void:
	if hero != "protagonist" or w.is_empty():
		return
	if last_weapon != "" and last_weapon != w:
		p.motion.signature()
		p.sfx.cue("quickdraw")
		Run.mastery.session.quick = 2.
		quickdraw = 3. if Run.skill("flash_draw") else 2.
		primed = true
	last_weapon = w


func load_rounds(count: int) -> void:
	for w in ["rifle","pistol"]:
		p.ammo[w] = mini(p.mag_size(w),p.ammo[w]+count)


func elimination() -> void:
	if hero == "volt":
		if lone and Run.skill("pressure"):
			p.heal(6)
		if shadow > 0 and Run.skill("phantom"):
			shadow = minf(6,shadow+1)
	if hero != "protagonist":
		return
	var drawn: String = p.weapon() if p.weapon() != "" else last_weapon
	if drawn.is_empty():
		return
	var stowed := "rifle" if drawn == "pistol" else "pistol"
	var capacity: int = p.mag_size(stowed)
	kills += 1
	if Run.skill("pocket_ace"):
		p.ammo[drawn] = mini(p.mag_size(drawn),p.ammo[drawn]+1)
	if Run.skill("house_credit") and p.ammo[stowed] >= capacity:
		p.restore_shield(5)
	if Run.skill("jackpot") and kills%5 == 0:
		load_rounds(999)
	if p.ammo[stowed] < capacity:
		var refill := roundi(capacity * Run.passive_value("encore") / 100.0)
		p.ammo[stowed] = mini(capacity, p.ammo[stowed] + maxi(1, refill))
		p.sfx.cue("encore",.36)
		encore = .55


func focus_percent(seconds: float) -> float:
	return minf(40. if Run.skill("sharp_eye") else 25., seconds * Run.passive_value("perfect_focus"))


# Resolve before armor. Only original gun hits carry the weapon key. Bursts,
# echoes and crescents can earn eliminations but never generate another combo.
func resolve_hit(foe: Node, damage: float, info: Dictionary) -> float:
	if p.dead:
		return damage
	if hero == "swarm":
		damage = p.trio.mark(foe, damage, info)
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
		var full := bonus >= (.4 if Run.skill("sharp_eye") else .25)
		if Run.skill("cold_snap") and foe.get("frozen_time") and foe.frozen_time > 0:
			damage *= 1.25
		if not info.get("crit", false) and (info.get("crit_margin", 1.0) < bonus or (full and Run.skill("deep_focus"))):
			info.crit = true
			damage *= p.crit_multiplier * Run.mult("crit_dmg")
		if info.get("crit",false) and Run.skill("trip_wire"):
			flash_cd = maxf(0,flash_cd-.5)
		hits += 1
		if hits >= Run.trigger_interval("double_exposure"):
			hits = 0
			FX.afterimage(foe, Color("#ffb634"))
			var echo := {"player": true, "kind": "echo"}
			var repeat_damage := damage * (Run.passive_value("double_exposure") / 100.0 + (.25 if Run.skill("burn_in") else 0.))
			var delay := .05 if Run.skill("time_lapse") else .15
			get_tree().create_timer(delay, false, true).timeout.connect(_echo.bind(weakref(foe), repeat_damage, echo))
			if Run.skill("triple_print"):
				get_tree().create_timer(delay+.25,false,true).timeout.connect(_echo.bind(weakref(foe),repeat_damage,echo.duplicate()))
			if Run.skill("backup_film"):
				p.ammo.rifle = mini(p.mag_size("rifle"),p.ammo.rifle+2)
			if Run.skill("light_leak"):
				_blast.call_deferred(foe.global_position,175.,25.,Color("ffb634"),"light_leak")
	return damage


func _combo(foe: Node, w: String) -> void:
	queue_redraw()
	var key := foe.get_instance_id()
	if marks.has(key):
		var last: String = marks[key].weapon
		if last.is_empty():
			return
		if last != w:
			marks[key] = {"weapon": "", "remaining": 2. if Run.skill("chain_fuse") else COMBO_CD}
			p.sfx.cue("hot_swap")
			Run.mastery.session.progress("protagonist",1)
			var radius := 240. if Run.skill("blast_zone") else 160.
			var power := Run.passive_value("hot_swap") * Run.mult("dmg")
			_blast(foe.global_position,radius,power,Color("#ff348a"))
			if Run.skill("aftershock"):
				get_tree().create_timer(.4,false,true).timeout.connect(_blast.bind(foe.global_position,radius,power*.5,Color("#ff348a"),"aftershock"))
			if Run.skill("live_ammo"):
				load_rounds(3)
			if Run.skill("blast_guard"):
				p.restore_shield(8)
			return
	marks[key] = {"weapon": w, "remaining": 6. if Run.skill("long_fuse") else 3.}


func _blast(at: Vector2, radius: float, power: float, tint: Color, source := "hot_swap") -> void:
	if is_inside_tree() and not p.dead:
		Explosion.blast(p.get_parent(),at,radius,power,tint,{"player":true,"kind":"hot_swap" if hero == "protagonist" else "echo","source":source})


func _echo(target: WeakRef, damage: float, info: Dictionary) -> void:
	var foe = target.get_ref()
	if hero == "photographer" and not p.dead and is_instance_valid(foe) and not foe.dead:
		p.sfx.cue("double_exposure")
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
			var cap := 40. if Run.skill("sharp_eye") else 25.
			var held := minf(8. if Run.skill("sharp_eye") else FOCUS_CAP, focus.get(foe, 0.0) + delta*(2. if p.flow.drive>0. else 1.))
			if focus_percent(held) >= cap and focus_percent(focus.get(foe,0.0)) < cap:
				p.sfx.cue("perfect_focus",1.2)
			next[foe] = held
			if held >= (.25 if Run.skill("fast_shutter") else FRAME_TIME):
				ready.append(foe)
	focus = next
	queue_redraw()
	if flash_cd > 0 or ready.size() < Run.passive_value("freeze_frame"):
		return
	flash_cd = Run.flash_cooldown(Run.copies("passive_1"))
	p.motion.signature()
	p.sfx.cue("freeze_frame")
	Run.mastery.session.record(0,ready.size())
	FX.flash(p)
	if Run.skill("ice_pack"):
		p.restore_shield(10)
	if Run.skill("film_roll"):
		p.ammo.rifle = p.mag_size("rifle")
		p.reload_timer = 0.
	var street := get_tree().get_first_node_in_group("street_terrain")
	var chain := {}
	if street: chain = street.reactions.begin(street.world_key(p.global_position),true)
	for foe in ready:
		if p.get("sets"): p.sets.photo(foe)
		if street:
			street.reactions.react(street.at(foe.global_position,foe.height),"frost",chain)
		var duration := .5 if foe.is_elite or foe.get("is_boss") == true else 1.5
		if Run.skill("stop_motion"):
			duration *= 1.5
		foe.frozen_time = maxf(foe.frozen_time, duration)
		FX.freeze(foe, duration)
		if Run.skill("flash_point"):
			foe.hit(20.,foe.global_position-Vector2(0,100+foe.height),Vector2.ZERO,{"player":true,"kind":"flash"})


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
	p.motion.signature()
	p.sfx.cue("perfect_step")
	Run.mastery.session.progress("volt",0)
	step_used = true
	var dir := -incoming.normalized()
	FX.crescent(p,dir)
	if Run.skill("edge_dance"):
		p.restore_shield(10)
	if Run.skill("quick_feet"):
		p.dash_charge_timer = maxf(0,p.dash_charge_timer-1.)
	if Run.skill("smoke_step"):
		shadow = maxf(shadow,1.)
	if Run.skill("cross_cut"):
		FX.crescent(p,-dir)
	if Run.skill("petal_storm"):
		for angle in [-.48,.48]:
			FX.crescent(p,dir.rotated(angle))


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
		draw_rect(Rect2(at + Vector2(-28, 81), Vector2(56 * mark.remaining / (6. if Run.skill("long_fuse") else 3.), 4)), pink)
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
		var bars := focus_percent(focus[foe]) / (8. if Run.skill("sharp_eye") else 5.)
		for i in 5:
			var bar := Rect2(at + Vector2(i * 12 - 28, 51), Vector2(9, 4))
			draw_rect(bar.grow(1), Color("#2d1622"))
			draw_rect(bar, Color(amber, clampf(bars - i, .17, 1)))
