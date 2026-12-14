extends "res://scripts/npc_wander.gd"
const Orb = preload("res://scripts/effects/neon_orb.gd")
const Beam = preload("res://scripts/effects/neon_beam.gd")
const RELEASE := .48
const LOCK := 1.08
const FIRE := 1.78
const RANGE := 830.0
@export var beam_damage := 32.0
@export var beam_cooldown := 11.0
var _move := ""
var _move_t := 0.0
var _beam_cd := 3.5
var _axis := Vector2.RIGHT
var _lift := 0.0
var _distance := 1.0


func _ready() -> void:
	super._ready()
	hit_material.shader = preload("res://scripts/shaders/ruffian.gdshader")
	sprite.pose(self,0)


func _can_aim_walk() -> bool:
	return true


func _update_animation(delta: float) -> void:
	_update_hit_feedback(delta)
	sprite.pose(self,delta)
	queue_redraw()


func _new_bullet() -> Bullet:
	return Orb.new()


func _muzzle_offset() -> Vector2:
	return sprite.palm


func beam_origin() -> Vector2:
	return sprite.to_global(sprite.palm)


func _shoot() -> void:
	_move = "aim"
	_move_t = 0
	velocity = Vector2.ZERO


func _chase(delta: float) -> void:
	_beam_cd -= delta
	if _move == "":
		if _beam_cd <= 0 and _can_see_player(true) and global_position.distance_to(player.global_position) < RANGE-80:
			EnemyAudio.play(self,"ruffian_drink")
			_move = "beam"
			_move_t = 0
			_beam_cd = beam_cooldown
			_face(player.global_position-global_position)
			velocity = Vector2.ZERO
			return
		super._chase(delta)
		return
	var previous := _move_t
	_move_t += delta
	velocity = Vector2.ZERO
	if _move == "aim":
		if previous < RELEASE and _move_t >= RELEASE and _can_see_player(true):
			_face(player.global_position-global_position)
			sprite.pose(self,0)
			super._shoot()
		if _move_t >= .85:
			_move = ""
		return
	if previous < LOCK and _move_t >= LOCK:
		if not _can_see_player(true):
			_move = ""
			return
		var offset := player.global_position-global_position
		_axis = offset.normalized() if offset.length() > 0 else Vector2.RIGHT
		_distance = maxf(1,offset.length())
		_lift = float(player.get("height")) if player.get("height") != null else 0.0
		_face(_axis)
	if previous < FIRE and _move_t >= FIRE:
		sprite.pose(self,0)
		_fire_beam()
	if _move_t >= 2.62:
		_move = ""
		fire_timer = draw_time


func _beam_end() -> Vector2:
	var end := global_position+_axis*RANGE
	var skip: Array[RID] = [get_rid()]
	for npc in get_tree().get_nodes_in_group("npc"):
		skip.append(npc.get_rid())
	if is_instance_valid(player) and player is CollisionObject2D:
		skip.append(player.get_rid())
	var query := PhysicsRayQueryParameters2D.create(global_position,end,1,skip)
	var hit := get_world_2d().direct_space_state.intersect_ray(query)
	return hit.get("position",end)


func _beam_height(distance: float) -> float:
	return lerpf(height,_lift,clampf(distance/_distance,0,1))


func _fire_beam() -> void:
	var end := _beam_end()
	var reach := global_position.distance_to(end)
	EnemyAudio.play(self,"ruffian_beam")
	var beam := Beam.new()
	beam.source = self
	beam.from = beam_origin()
	beam.to = end-Vector2(0,95+_beam_height(reach))
	beam.life = .59
	beam.sparks = false
	get_parent().add_child(beam)
	if not is_instance_valid(player) or player.get("dead") == true or not player.has_method("hit"):
		return
	var delta_pos := player.global_position-global_position
	var along := delta_pos.dot(_axis)
	var h := float(player.get("height")) if player.get("height") != null else 0.0
	if along < 0 or along > reach or absf(delta_pos.cross(_axis)) > 54 or absf(h-_beam_height(along)) >= 40:
		return
	var mult := 1.0+_damage_boost if buffs.has("gun") else 1.0
	player.hit(beam_damage*mult*Run.enemy_damage_mult(),player.global_position-Vector2(0,95+h),
		_axis,{"kind":"beam","attacker":self})


func _draw() -> void:
	super._draw()
	if _move == "beam" and _move_t >= LOCK and _move_t < FIRE:
		var start := Vector2.UP*height
		var end := _beam_end()-global_position
		end.y -= _beam_height(end.length())
		var k := (_move_t-LOCK)/(FIRE-LOCK)
		draw_line(start,end,Color(1,.03,.43,.16),54)
		for s: int in [-1,1]:
			var offset := _axis.orthogonal()*27*s
			draw_line(start+offset,end+offset,Color(1,.2,.65,.5+k*.5),2,true)
		draw_line(start,start.lerp(end,k),Color.WHITE,2,true)


func _use_ability(_m: float) -> void:
	if is_instance_valid(player) and not player.dead:
		_see_player_at()
		_set_state(State.CHASE)
		_beam_cd = 0


func _teleport(light: Node) -> Node:
	_move = ""
	return super._teleport(light)


func _go_down() -> void:
	_move = ""
	super._go_down()


func _come_back() -> void:
	_beam_cd = 3.5
	super._come_back()
