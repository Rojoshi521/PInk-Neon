extends "res://scripts/npc_wander.gd"

const CONTACT := .32
const CHARGE := .5
const TICK := .25
const RANGE := 580.0
@export var claw_damage := 15.0
@export var beam_dps := 8.0
@export var tracking_speed := 2.4
var action := ""
var elapsed := 0.0
var axis := Vector2.RIGHT
var aim := Vector2.RIGHT
var charge := 0.0
var exposure := 0.0
var beam_end := Vector2.ZERO
var touching := false
var lead := 1.0


func _ready() -> void:
	super._ready()
	sprite.pose(self,0)


func _update_animation(delta: float) -> void:
	if state!=State.CHASE or dead:
		_stop_beam()
	_update_hit_feedback(delta)
	sprite.pose(self,delta)
	queue_redraw()


func _begin(next: String) -> void:
	action = next
	elapsed = 0
	velocity = Vector2.ZERO


func _clear_distance(offset: Vector2) -> float:
	var skip := _target_exclusions()
	for npc in get_tree().get_nodes_in_group("npc"):
		skip.append(npc.get_rid())
	var ray := PhysicsRayQueryParameters2D.create(global_position,global_position+offset,17,skip)
	var hit := get_world_2d().direct_space_state.intersect_ray(ray)
	return offset.length() if hit.is_empty() else global_position.distance_to(hit.position)


func _stop_beam() -> void:
	charge = 0
	exposure = 0
	touching = false


func _track(delta: float, offset: Vector2) -> void:
	if offset.length()>RANGE or absf(player.height-height)>36 or emp_timer>0:
		_stop_beam()
		return
	var active_time := maxf(0,delta-(CHARGE-charge))
	if charge==0:
		EnemyAudio.play(self,"crab_lock")
		aim = offset.normalized()
	else:
		aim = Vector2.from_angle(rotate_toward(aim.angle(),offset.angle(),tracking_speed*delta))
	charge = minf(CHARGE,charge+delta)
	if charge >= CHARGE:
		EnemyAudio.play(self,"crab_beam",EnemyAudio.Lane.ATTACK,.39)
	var along := offset.dot(aim)
	var reach := _clear_distance(aim*RANGE)
	touching = along>=0 and along<=reach and absf(offset.cross(aim))<=21
	beam_end = aim*(along if touching else reach)-Vector2.DOWN*93
	if not touching:
		exposure = 0
		return
	beam_end.y -= player.height-height
	exposure += active_time
	while exposure+.000001>=TICK and not dead and not player.dead:
		exposure = maxf(0,exposure-TICK)
		player.hit(beam_dps*TICK*Run.enemy_damage_mult(),global_position+beam_end-Vector2.DOWN*height,
			aim,{"kind":"beam","attacker":self})


func _chase(delta: float) -> void:
	if not _can_see_player(true):
		_stop_beam()
		_begin("")
		super._chase(delta)
		return
	_see_player_at()
	var offset := last_seen-global_position
	var distance := (offset*Vector2(1,1.6)).length()
	var level := absf(player.height-height)<=36
	if action=="claw":
		var previous := elapsed
		elapsed += delta
		if previous<CONTACT and elapsed>=CONTACT:
			EnemyAudio.play(self,"crab_claw",EnemyAudio.Lane.ATTACK)
		if previous<CONTACT and elapsed>=CONTACT and level and distance<=126:
			if axis.dot(offset.normalized())>.48 and _clear_distance(offset)+.01>=offset.length():
				player.hit(claw_damage*Run.enemy_damage_mult(),player.global_position-Vector2(0,60+player.height),
					axis,{"kind":"melee","attacker":self})
		if elapsed>=1.12:
			_begin("")
	elif level and distance<=108:
		axis = offset.normalized()
		_face(axis)
		lead *= -1
		_begin("claw")
	else:
		_move_to(last_seen,chase_speed,delta,last_seen_piece)
		anim_action = "run"
	_track(delta,player.global_position-global_position)


func _shoot() -> void:
	pass


func _use_ability(_m: float) -> void:
	if is_instance_valid(player) and not player.dead:
		_see_player_at()
		_set_state(State.CHASE)


func stagger(seconds: float, push := Vector2.ZERO) -> void:
	_stop_beam()
	_begin("")
	super.stagger(seconds,push)


func _teleport(light: Node) -> Node:
	_stop_beam()
	_begin("")
	return super._teleport(light)


func _go_down() -> void:
	_stop_beam()
	_begin("")
	super._go_down()


func _draw() -> void:
	draw_set_transform(Vector2.UP*height,0,Vector2(1,.5))
	draw_circle(Vector2.ZERO,51,Color(0,0,0,.48))
