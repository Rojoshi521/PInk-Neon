extends RefCounted
## Per-player reserves and blue chip triggers. A shield break or refill is an
## actual change in the base shield, never a change to a temporary layer.

const CastFX = preload("res://scripts/effects/cast_fx.gd")

var build = Run
var hostile := false
var timed := 0.0
var timed_left := 0.0
var afterglow := 0.0
var glow_left := 0.0
var stored := 0.0
var _full_time := 0.0
var _glow_cd := 0.0
var _exit_cd := 0.0
var _pulse_cd := 0.0
var _breaker_ready := true


func total() -> float:
	return timed + afterglow + stored


func add_timed(amount: float, seconds: float) -> void:
	timed += amount
	timed_left = maxf(timed_left, seconds)


## Spend temporary shield first, starting with the layer that expires soonest.
func absorb(damage: float) -> float:
	if damage <= 0.0 or total() <= 0.0:
		return 0.0
	var used := minf(damage, timed + afterglow)
	var from_glow := minf(afterglow, used) if glow_left <= timed_left else maxf(0.0, used - timed)
	afterglow = maxf(0.0, afterglow - from_glow)
	timed = maxf(0.0, timed - (used - from_glow))
	var from_storage := minf(stored, damage - used)
	stored -= from_storage
	return used + from_storage


func sync_chips(p) -> void:
	var maximum: float = p.max_shield()
	stored = minf(stored, build.power("cold_storage"))
	afterglow = minf(afterglow, build.power("afterglow"))
	if not build.has("cold_storage") or maximum <= 0.0:
		stored = 0.0
		_full_time = 0.0
	if p.shield < maximum:
		_full_time = 0.0
	if not build.has("afterglow") or maximum <= 0.0:
		afterglow = 0.0
		glow_left = 0.0
		_glow_cd = 0.0
	if not build.has("exit_plan"):
		_exit_cd = 0.0
	if not build.has("full_circuit"):
		_pulse_cd = 0.0
	if not build.has("circuit_breaker"):
		_breaker_ready = true
	else:
		check_rearm(p)


func check_rearm(p) -> void:
	if not _breaker_ready and p.shield > 0.0 and p.shield >= p.max_shield() * build.power("circuit_breaker"):
		_breaker_ready = true


func tick(p, delta: float) -> void:
	_glow_cd = maxf(0.0, _glow_cd - delta)
	_exit_cd = maxf(0.0, _exit_cd - delta)
	_pulse_cd = maxf(0.0, _pulse_cd - delta)
	timed_left = maxf(0.0, timed_left - delta)
	glow_left = maxf(0.0, glow_left - delta)
	if timed_left <= 0.0:
		timed = 0.0
	if glow_left <= 0.0:
		afterglow = 0.0
	if p.shield <= 0.0 or p.shield < p.max_shield():
		_full_time = 0.0
		return
	_breaker_ready = true
	if stored < build.power("cold_storage"):
		_full_time += delta
		if _full_time >= 5.0 or is_equal_approx(_full_time, 5.0):
			stored = build.power("cold_storage")
			_full_time = 0.0
			p._say("COLD STORAGE", "blue")


func leave_light(p) -> void:
	if build.has("afterglow") and _glow_cd <= 0.0 and p.max_shield() > 0.0:
		afterglow = build.power("afterglow")
		glow_left = 5.0
		_glow_cd = 8.0
		p._say("AFTERGLOW", "blue")


## Called only when a hit actually spends base shield. Return the spillover.
func on_damage(p, excess: float) -> float:
	_full_time = 0.0
	if p.shield > 0.0:
		return excess
	var escape: bool = build.has("exit_plan") and _exit_cd <= 0.0 and p.dash_charges < p.max_dash_charges()
	if escape:
		p.dash_charges += 1
		p.dash_cooldown_timer = 0.0
		if p.dash_charges == p.max_dash_charges():
			p.dash_charge_timer = 0.0
		_exit_cd = build.power("exit_plan")
	if build.has("circuit_breaker") and _breaker_ready:
		_breaker_ready = false
		if excess > 0.0:
			p._say("CIRCUIT BREAKER + DASH" if escape else "CIRCUIT BREAKER", "blue")
			return 0.0
	if escape:
		p._say("EXIT PLAN", "blue")
	return excess


func on_refill(p) -> void:
	_breaker_ready = true
	if not build.has("full_circuit") or _pulse_cd > 0.0:
		return
	_pulse_cd = 8.0
	var tree: SceneTree = p.get_tree()
	var radius: float = build.power("full_circuit")
	for b in tree.get_nodes_in_group("net_player_shot" if hostile else "enemy_bullet"):
		_intercept(b, b.global_position + Vector2(0, b.height) - p.global_position, radius)
	for g in ([] if hostile else tree.get_nodes_in_group("enemy_grenade")):
		_intercept(g, g.floor_position() - p.global_position, radius)
	CastFX.play(p.get_parent(), "full_circuit", p.global_position - Vector2(0, p.height), radius, Color("#42bcff"), 0.46)
	p._say("FULL CIRCUIT", "blue")


func _intercept(projectile: Node, offset: Vector2, radius: float) -> void:
	if Vector2(offset.x, offset.y * 2.0).length_squared() <= radius * radius:
		# Prevent a final collision before queued deletion at the end of this frame.
		projectile.set_physics_process(false)
		projectile.set_process(false)
		projectile.queue_free()
