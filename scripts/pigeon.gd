extends "res://scripts/npc_wander.gd"

const Bomb = preload("res://scripts/effects/pigeon_bomb.gd")
const RELEASE := .46
const TAKEOFF := .55
const PASS_TIME := 1.16
const RETURN_TIME := 1.45
@export var flight_cooldown := 11.0
@export var bomb_damage := 22.0
var cooldown := 3.0
var action := ""
var elapsed := 0.0
var lift := 0.0
var heading := 0
var launch := Vector2.ZERO
var mark := Vector2.ZERO
var axis := Vector2.ZERO
var drops := 0
var altitude := 0.0
var saved_layer := 0


func _ready() -> void:
	super._ready()
	sprite.pose(self,0)


func _update_animation(delta: float) -> void:
	_update_hit_feedback(delta)
	sprite.position.y -= lift
	$Hitbox.position.y = -height-lift
	nameplate.position.y = -nameplate_height-height-lift
	sprite.pose(self,delta)
	queue_redraw()


func _shoot() -> void:
	if action=="":
		action = "turn"
		elapsed = 0
		heading = DIRECTIONS.find(facing)
		velocity = Vector2.ZERO


func _new_bullet() -> Bullet:
	return preload("res://scripts/effects/pigeon_drop.gd").new()


func _muzzle_offset() -> Vector2:
	return sprite.vent


func _chase(delta: float) -> void:
	cooldown -= delta
	var previous := elapsed
	elapsed += delta
	if action=="turn":
		var turn := smoothstep(0,.32,elapsed)*(1-smoothstep(.58,.91,elapsed))
		facing = DIRECTIONS[(heading+roundi(turn*4))%8]
		if previous < RELEASE and elapsed >= RELEASE and _can_see_player(true):
			_face(global_position-player.global_position)
			sprite.pose(self,0)
			super._shoot()
		if elapsed >= .92:
			action = ""
		return
	if action=="flight":
		_fly()
		return
	if cooldown<=0 and root_timer<=0 and _can_see_player(true) and player.is_in_group("player") and global_position.distance_to(player.global_position)<=630:
		launch = global_position
		mark = player.global_position
		axis = launch.direction_to(mark)
		if axis.is_zero_approx():
			axis = Vector2.RIGHT
		axis /= (axis*Vector2(1,2)).length()
		altitude = maxf(height,player.height)+165
		drops = 0
		elapsed = 0
		EnemyAudio.play(self,"pigeon_flight")
		action = "flight"
		cooldown = flight_cooldown
		velocity = Vector2.ZERO
		saved_layer = collision_layer
		collision_layer = 0
		z_index = 8
		_face(axis)
		return
	super._chase(delta)


func _fly() -> void:
	var first := mark-axis*155
	var last := mark+axis*155
	var t := elapsed-TAKEOFF
	if t<0:
		var k := smoothstep(0,TAKEOFF,elapsed)
		global_position = launch.lerp(first,k)
		lift = (altitude-height)*k
	elif t<PASS_TIME:
		global_position = first.lerp(last,t/PASS_TIME)
		lift = altitude-height
	else:
		var k := clampf((t-PASS_TIME)/RETURN_TIME,0,1)
		var previous := global_position
		global_position = last.lerp(launch,k)+axis.orthogonal()*sin(PI*k)*95
		_face(global_position-previous)
		lift = (altitude-height)*(1-smoothstep(.61,1,k))
	while drops<3 and t>=drops*PASS_TIME*.5:
		_drop(first+axis*155*drops)
		drops += 1
	if t>=PASS_TIME+RETURN_TIME:
		_finish()


func _drop(at: Vector2) -> void:
	EnemyAudio.play(self,"pigeon_drop")
	var bomb := Bomb.new()
	bomb.thrower = self
	bomb.from = at
	bomb.to = at
	for piece in get_tree().get_nodes_in_group("walkable"):
		bomb.to_height = maxf(bomb.to_height,piece.height_at(at))
	bomb.from_height = maxf(altitude+28,bomb.to_height+45)
	bomb.radius = 110
	bomb.flight_time = .51
	bomb.fuse = .48
	bomb.damage = bomb_damage
	bomb.fire_time = 0
	get_parent().add_child(bomb)


func _finish() -> void:
	if action=="flight":
		global_position = launch
		collision_layer = saved_layer
		_update_height()
		lift = 0
		$Hitbox.position.y = -height
		nameplate.position.y = -nameplate_height-height
	action = ""
	fire_timer = draw_time


func _use_ability(_m: float) -> void:
	if is_instance_valid(player) and not player.dead:
		_see_player_at()
		_set_state(State.CHASE)
		cooldown = 0


func stagger(seconds: float, push := Vector2.ZERO) -> void:
	_finish()
	super.stagger(seconds,push)


func _teleport(light: Node) -> Node:
	_finish()
	return super._teleport(light)


func _go_down() -> void:
	_finish()
	super._go_down()


func _come_back() -> void:
	cooldown = 3
	super._come_back()
