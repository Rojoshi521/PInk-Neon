extends "res://scripts/npc_wander.gd"

const Field = preload("res://scripts/effects/lamplighter_light.gd")
const Sparks = preload("res://scripts/effects/sparks.gd")
const HUES := ["red","orange","green","blue","purple"]
var hues := ["orange","green"]
var lamps := []
var firing_arm := 0
var flood_left := 0.
var flood_cd := 3.
var cast_left := 0.
var flare_cd := 11.


func _ready() -> void:
	super._ready()
	sprite.pose(self,0.)


func lamp_color(i: int) -> Color:
	if i < lamps.size() and is_instance_valid(lamps[i]):
		if not lamps[i].is_lit():
			return Color("544757")
		return Field.COLS[lamps[i].colour]
	return Field.COLS[hues[i]]


func _update_animation(delta: float) -> void:
	_update_hit_feedback(delta)
	sprite.pose(self,delta)


func _can_aim_walk() -> bool:
	return true


func _shot_directions(dir: Vector2) -> Array[Vector2]:
	var spread: Array[Vector2] = []
	for i in range(-3,4):
		spread.append(dir.rotated(i*.119))
	return spread


func _shoot() -> void:
	if cast_left > 0:
		return
	firing_arm = _burst_n%2
	sprite.aim = 1.
	sprite.kick[firing_arm] = 0.
	sprite.pose(self,0.)
	bullet_color = lamp_color(firing_arm)
	super._shoot()
	sprite.kick[firing_arm] = 1.


func _muzzle_offset() -> Vector2:
	return sprite.muzzle(firing_arm)


func _physics_process(delta: float) -> void:
	if not dead and frozen_time <= 0:
		var dt := delta*Run.enemy_time*(.25 if stasis_timer > 0 else 1.)
		flood_left = maxf(0.,flood_left-dt)
		flood_cd -= dt
		flare_cd -= dt
		if cast_left > 0:
			var before := cast_left
			cast_left = maxf(0.,cast_left-dt)
			if before > .45 and cast_left <= .45 and is_instance_valid(player) and not player.dead:
				_launch()
	super._physics_process(delta)


func _chase(delta: float) -> void:
	if cast_left > 0:
		velocity = Vector2.ZERO
		return
	if flood_left <= 0 and _burst_n == 0 and emp_timer <= 0 and _can_see_player(true):
		if flare_cd <= 0:
			cast_left = 1.
			flare_cd = 22.
			velocity = Vector2.ZERO
			nameplate.status = "LIGHTFALL"
			_face(player.global_position-global_position)
			return
		if flood_cd <= 0 and global_position.distance_to(player.global_position) <= aim_range:
			_flood()
	super._chase(delta)


func _move_to(point: Vector2, speed: float, delta: float, piece: Node = null) -> bool:
	if flood_left > 0 or cast_left > 0:
		velocity = Vector2.ZERO
		return false
	return super._move_to(point,speed,delta,piece)


func _use_ability(_m: float) -> void:
	flood_cd = 0.


func _flood() -> void:
	EnemyAudio.play(self,"lamp_flood")
	flood_left = 6.
	flood_cd = 16.
	velocity = Vector2.ZERO
	lamps.clear()
	for i in 2:
		hues[i] = HUES.pick_random()
		var beam := Field.new()
		beam.shoulder = i
		beam.colour = hues[i]
		beam.radius = 570.
		beam.mount_lift = height
		beam.heading = ((player.global_position-global_position)/Field.ISO).angle()
		add_child(beam)
		lamps.append(beam)


func _launch() -> void:
	EnemyAudio.play(self,"lamp_launch")
	var nav := get_world_2d().navigation_map
	var base := randf()*TAU
	for i in 3:
		var flare := Field.new()
		flare.colour = HUES.pick_random()
		flare.radius = 139.
		flare.life = 10.
		var dest := player.global_position+Vector2.from_angle(base+i*TAU/3)*128.*Field.ISO
		var deck := Walkable.level_height(get_tree(),dest,player.get("on_piece"))
		if deck[1] != null:
			flare.mount_lift = deck[0]
		elif NavigationServer2D.map_get_iteration_id(nav) > 0 and not NavigationServer2D.map_get_regions(nav).is_empty():
			dest = NavigationServer2D.map_get_closest_point(nav,dest)
		flare.position = get_parent().to_local(dest)
		flare.launch = global_position+sprite.muzzle(i%2)-Vector2.DOWN*height-dest
		get_parent().add_child(flare)
	sprite.kick = [1.,1.]


func _go_down() -> void:
	cast_left = 0
	flood_left = 0
	for beam in lamps:
		if is_instance_valid(beam):
			beam.queue_free()
	for i in HUES.size():
		var flash := Sparks.take(Sparks) as Sparks
		flash.position = position+Vector2(0,-height-85)
		flash.color = Field.COLS[HUES[i]]
		flash.direction = Vector2.from_angle(i*TAU/HUES.size())
		flash.life = .54
		get_parent().add_child(flash)
	super._go_down()


func _come_back() -> void:
	lamps.clear()
	flood_cd = 3.
	flare_cd = 11.
	super._come_back()
