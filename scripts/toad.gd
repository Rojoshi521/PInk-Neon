extends "res://scripts/npc_wander.gd"

const REACH := 590.0
const WIDTH := 35.0
const WINDUP := .48
const EXTEND := .19
const POP := .84
const RADIUS := 205.0
@export var punch_damage := 17.0
@export var burst_damage := 28.0
@export var burst_cooldown := 9.0
var cooldown := 2.0
var action := ""
var elapsed := 0.0
var axis := Vector2.RIGHT
var reach := 0.0
var tip := 0.0
var stopped := false


func _ready() -> void:
	super._ready()
	sprite.pose(self,0)


func _update_animation(delta: float) -> void:
	_update_hit_feedback(delta)
	sprite.pose(self,delta)
	queue_redraw()


func _begin(next: String) -> void:
	action = next
	tip = 0
	stopped = false
	elapsed = 0
	velocity = Vector2.ZERO


func _clear_distance(offset: Vector2) -> float:
	var skip := _target_exclusions()
	for npc in get_tree().get_nodes_in_group("npc"):
		skip.append(npc.get_rid())
	var ray := PhysicsRayQueryParameters2D.create(global_position,global_position+offset,17,skip)
	var hit := get_world_2d().direct_space_state.intersect_ray(ray)
	return offset.length() if hit.is_empty() else global_position.distance_to(hit.position)


func _chase(delta: float) -> void:
	cooldown -= delta
	var before := elapsed
	elapsed += delta
	if action=="tongue":
		if before < WINDUP and elapsed >= WINDUP:
			EnemyAudio.play(self,"toad_tongue",EnemyAudio.Lane.ATTACK)
		if elapsed>=WINDUP and before<WINDUP+EXTEND and not stopped:
			_extend()
		if elapsed>WINDUP+EXTEND:
			tip = reach*(1-smoothstep(.72,1.01,elapsed))
		if elapsed>=1.67:
			_begin("")
		return
	if action=="burst":
		if before<POP and elapsed>=POP:
			EnemyAudio.play(self,"toad_burst")
			_burst()
		if elapsed>=POP+.68:
			_begin("")
		return
	if not _can_see_player(true):
		super._chase(delta)
		return
	_see_player_at()
	var offset := last_seen-global_position
	axis = offset.normalized() if offset.length()>0 else Vector2.RIGHT
	_face(axis)
	var level := absf(player.height-height)<=36
	if cooldown<=0 and level and (offset*Vector2(1,2)).length()<=RADIUS:
		cooldown = burst_cooldown
		_begin("burst")
	elif level and offset.length()<=REACH:
		reach = _clear_distance(axis*REACH)
		_begin("tongue")
	else:
		_move_to(last_seen,chase_speed,delta,last_seen_piece)
		anim_action = "run"


func _extend() -> void:
	var previous := tip
	reach = minf(reach,_clear_distance(axis*reach))
	tip = minf(reach,REACH*(elapsed-WINDUP)/EXTEND)
	if not is_instance_valid(player) or player.dead or absf(player.height-height)>36:
		return
	var offset := player.global_position-global_position
	var along := offset.dot(axis)
	if along<previous-WIDTH or along>tip+WIDTH or along<0 or absf(offset.cross(axis))>WIDTH:
		return
	if _clear_distance(offset)+.01<offset.length():
		return
	stopped = true
	reach = clampf(along,0,reach)
	tip = reach
	player.hit(punch_damage*Run.enemy_damage_mult(),player.global_position-Vector2(0,69+player.height),
		axis,{"kind":"melee","attacker":self,"knockback":170.0})


func _burst() -> void:
	if not is_instance_valid(player) or player.dead or absf(player.height-height)>36:
		return
	var offset := player.global_position-global_position
	if (offset*Vector2(1,2)).length()<=RADIUS and _clear_distance(offset)+.01>=offset.length():
		player.hit(burst_damage*Run.enemy_damage_mult(),player.global_position-Vector2(0,75+player.height),
			offset.normalized(),{"kind":"explosive","attacker":self,"knockback":225.0})


func _shoot() -> void:
	pass


func _use_ability(_m: float) -> void:
	if is_instance_valid(player) and not player.dead:
		_see_player_at()
		_set_state(State.CHASE)
		cooldown = 0


func stagger(seconds: float, push := Vector2.ZERO) -> void:
	_begin("")
	super.stagger(seconds,push)


func _teleport(light: Node) -> Node:
	_begin("")
	return super._teleport(light)


func _go_down() -> void:
	_begin("")
	super._go_down()


func _come_back() -> void:
	cooldown = 2
	super._come_back()


func _draw() -> void:
	draw_set_transform(Vector2.UP*height,0,Vector2(1,.5))
	draw_circle(Vector2.ZERO,49,Color(0,0,0,.48))
	if action=="tongue" and elapsed<WINDUP:
		draw_set_transform(Vector2.UP*height,0,Vector2.ONE)
		draw_line(Vector2.ZERO,axis*reach,Color(1,.13,.43,.13),WIDTH*2)
		draw_dashed_line(Vector2.ZERO,axis*reach,Color(1,.41,.69,.85),3,15)
	elif action=="burst":
		var k := clampf((elapsed-POP)/.48,0,1)
		draw_circle(Vector2.ZERO,RADIUS,Color(1,.65,.03,(.14+.32*float(elapsed>=POP))*(1-k)))
		draw_arc(Vector2.ZERO,RADIUS,0,TAU,60,Color(1,.75,.11,1-k),5,true)
		if elapsed<POP:
			draw_arc(Vector2.ZERO,RADIUS*(1-elapsed/POP),0,TAU,60,Color.WHITE,3,true)
		else:
			draw_arc(Vector2.ZERO,RADIUS*sqrt(k),0,TAU,60,Color(.9,1,.24,1-k),12,true)
