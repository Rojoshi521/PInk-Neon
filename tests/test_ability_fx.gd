extends SceneTree
## godot --headless --path . --fixed-fps 60 --script res://tests/test_ability_fx.gd
## With a renderer, append -- --preview for snapshots of selected live activations.
const Augments = preload("res://scripts/run/augment_db.gd")
const Equipment = preload("res://scripts/run/equipment_db.gd")
const StatusFX = preload("res://scripts/effects/status_fx.gd")
const CastFX = preload("res://scripts/effects/cast_fx.gd")
const PREVIEWS := ["mirror_field", "singularity", "deathmark", "shield_surge", "thruster_pack",
	"kinetic_slam", "spectrum_drone", "medical_station", "sentry_turret", "magnetic_barrier"]
# Non-status effects are animated on their real field, projectile, or device node.
const DIRECT := {
	"false_reality": "illusion_field", "afterimage_aug": "exploding_decoy",
	"hardlight_dome": "hardlight_dome", "singularity": "singularity",
	"life_drain": "tether", "rupture": "bullet", "ricochet_array": "homing_orb",
	"sentry_turret": "sentry_turret", "rail_cannon": "rail_cannon",
	"magnetic_barrier": "barrier_device",
	"seeker_drone": "homing_orb",
	"guardian_drone": "follow_drone", "interference_drone": "follow_drone",
	"portable_emitter": "portable_light", "spectrum_drone": "portable_light"
}
const ZONES := {
	"extraction_beacon": "beacon", "kinetic_launchpad": "launchpad",
	"signal_scrambler": "scrambler",
	"interceptor_array": "interceptor", "medical_station": "medical"
}
const THROWS := ["stasis_projector", "nanite_canister"]
var failures := 0
var world: Node2D
var p
var foe
var preview := false
var player_scene: PackedScene
var guard_scene: PackedScene


func _initialize() -> void:
	preview = OS.get_cmdline_user_args().has("--preview")
	call_deferred("_run")


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _has_cast(id: String) -> bool:
	for node in world.get_children():
		if node is CastFX and node.kind == id:
			return true
	return false


func _effect(script: String, kind := "") -> bool:
	for child in world.get_children():
		if child.get_script() and child.get_script().resource_path == "res://scripts/effects/" + script + ".gd":
			if kind == "" or child.get("kind") == kind:
				return true
	return false


func _setup() -> void:
	world = Node2D.new()
	root.add_child(world)
	current_scene = world
	p = player_scene.instantiate()
	p.position = Vector2(735, 603)
	p.get_node("Camera2D").enabled = false
	world.add_child(p)
	foe = guard_scene.instantiate()
	foe.position = p.position + Vector2(398, 72)
	foe.max_health = 10000
	world.add_child(foe)
	foe.set_physics_process(false)
	p.aim_override = foe.position - Vector2(0, 80)
	await _frames(3)


func _exercise(entry: Dictionary, gear: bool) -> void:
	var id: String = entry.id
	var variant_id := 0
	if not gear and "--mastery" in OS.get_cmdline_user_args():
		var run = root.get_node("Run")
		assert(run.mastery.path.is_empty())
		for hero in Augments.BY_RIDER:
			var index: int = Augments.BY_RIDER[hero].find(id)
			if index<0: continue
			run.new_run(hero)
			run.mastery.earn(hero,43000)
			variant_id = run.mastery.TRACKS[15+index][1]
			_check(run.mastery.equip(hero,15+index,variant_id),id+" failed to equip")
		_check(variant_id!=0,id+" missing alternate")
	await _setup()
	if id == "execution":
		foe.position = p.position + Vector2(119, 0)
	if entry.target == "light":
		var light = load("res://scripts/effects/portable_light.gd").new()
		world.add_child(light)
		light.position = foe.position
	if id == "deja_vu":
		p.position.x -= 175
	var ab = p.abilities
	ab.last_id = "shield_surge"
	var slot := 4 if gear else 0
	ab.slots[slot] = id
	if gear:
		ab.use_equipment()
	else:
		ab.use(slot)
	_check(ab.charges[slot] == 0, id + " failed to activate")
	for node in world.get_children():
		if node.has_method("_pick"):
			node._pick("blue")
	await _frames(3)
	if id in StatusFX.TIMERS:
		var actor = foe if entry.target == "enemy" else p
		var fx = actor.get_node_or_null("VFX_" + id)
		_check(fx != null and fx._t > 0.0, id + " missing status animation")
		if fx:
			StatusFX.attach(actor, id)
			_check(fx._t == 0.0 and fx == actor.get_node("VFX_" + id), id + " duplicate on refresh")
	elif id in DIRECT:
		_check(_effect(DIRECT[id]), id + " did not spawn " + DIRECT[id])
	elif id in ZONES:
		_check(_effect("zone_device", ZONES[id]), id + " missing device")
	elif id in THROWS:
		_check(_effect("thrown_device", id), id + " missing airborne model")
	elif id == "kinetic_slam":
		_check(p._vaulting and not _has_cast(id), "Slam fired before landing")
	else:
		_check(_has_cast(id), id + " missing cast animation")
	if id == "blink":
		_check(_has_cast("exit"), "Blink missing departure")
	if id in THROWS or id == "kinetic_slam":
		await _frames(36)
		if id == "kinetic_slam":
			_check(_has_cast(id), id + " missing impact")
		if id == "stasis_projector":
			_check(_effect("zone_device", "stasis"), "Missing stasis field")
		if id == "nanite_canister":
			_check(_effect("damage_field"), "Missing nanite swarm")
	if variant_id:
		_check(p.impacts.active.any(func(f): return f.reward==variant_id),id+" missed mastery cast")
		if id=="ricochet_array":
			_check(world.get_children().any(func(n): return n.get("pinball")==true),"No pinball projectile")
	if id == "extraction_beacon":
		ab._beacon_return()
		_check(_has_cast("recall"), "Extraction missing recall")
	if id == "rail_cannon":
		await _frames(93)
	if preview and id in PREVIEWS:
		await _frames(10)
		await RenderingServer.frame_post_draw
		var result := root.get_texture().get_image().save_png("res://tests/results/fx_" + id + ".png")
		_check(result == OK, "Saving " + id)
	if id == "life_support":
		p._fatal()
		_check(_has_cast("revive") and not p.dead, "Missing life support rescue")
		await _frames(3)
		_check(not p.has_node("VFX_life_support"), "Consumed life support still visible")
	if id == "deathmark":
		foe.deathmark_timer = 0.0
		await _frames(3)
		_check(not foe.has_node("VFX_deathmark"), "Stale target marker")
	if id == "mutation":
		var fx = p.get_node("VFX_mutation")
		var t: float = fx._t
		paused = true
		await _frames(4)
		paused = false
		_check(fx._t == t, "Status animation ran during pause")
	if id == "blackout":
		await _frames(45)
		_check(not _has_cast(id), "Blackout did not expire")
	if id == "time_fracture":
		ab._fracture_time = 0.001
		await _frames(3)
		_check(root.get_node("Run").enemy_time == 1.0, "Enemy time did not reset")
	world.queue_free()
	await _frames(2)


func _run() -> void:
	if preview:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://tests/results"))
	player_scene = load("res://scenes/player.tscn")
	guard_scene = load("res://scenes/characters/guard_h1.tscn")
	for entry in Augments.AUGMENTS:
		await _exercise(entry, false)
	for entry in Equipment.EQUIPMENT:
		await _exercise(entry, true)
	print("Ability visuals: %d augments, %d equipment, %d failures" % [Augments.AUGMENTS.size(), Equipment.EQUIPMENT.size(), failures])
	quit(1 if failures else 0)
