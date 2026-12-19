extends "res://scripts/npc_wander.gd"
## All city recruits share the existing patrol, navigation, status and hit
## pipelines. Combat winds up against a fixed point, then resolves in enemy time.
const Moves = preload("res://scripts/streets/moves.gd")
const Telegraph = preload("res://scripts/streets/telegraph.gd")
const ISO := Vector2(1,1.6)

@export var kind := ""
@export var windup := .5
@export var duration := .5
@export var cooldown := 2.

var action := ""
var elapsed := 0.
var wait := 0.
var aim := Vector2.RIGHT
var origin := Vector2.ZERO
var mark := Vector2.ZERO
var turn := 0
var vulnerable := 0.
var camouflage := 0.
var camouflage_color := Color.WHITE
var bonus_scrap := 0
var wall_lift := 0.
var wall_normal := Vector2.ZERO
var probe_time := 0.
var moves = Moves.new()
@onready var effects = Telegraph.new()


func _ready():
	super._ready()
	aim = Vector2.from_angle(DIRECTIONS.find(facing)*PI/4.)
	add_child(effects)
	moves.setup(self)
	sprite.pose(self,0.)


func _update_animation(delta: float):
	_update_hit_feedback(delta)
	sprite.pose(self,delta)
	effects.position.y = -height
	effects.queue_redraw()


func _draw():
	draw_set_transform(Vector2.UP*height,0,Vector2(1,.43))
	draw_circle(Vector2.ZERO,48. if is_elite else 36.,Color(0,0,0,.43))


func _physics_process(delta: float):
	if dead and state_timer>.65: return
	if not dead and frozen_time<=0:
		var dt := delta*Run.enemy_time*(.25 if stasis_timer>0 else 1.)
		vulnerable = maxf(0.,vulnerable-dt)
		camouflage = maxf(0.,camouflage-dt)
		wait = maxf(0.,wait-dt)
		if kind=="spider": _crawl(dt)
		moves.maintain(dt)
		if action!="" and (state!=State.CHASE or not is_instance_valid(player) or player.get("dead")==true):
			cancel()
	super._physics_process(delta)


func clear_path(point: Vector2, other: Node = null) -> bool:
	var skip := _target_exclusions()
	if other is CollisionObject2D: skip.append(other.get_rid())
	var ray := PhysicsRayQueryParameters2D.create(global_position,point,collision_mask,skip)
	var space := get_world_2d().direct_space_state
	# Allied bodies are not cover. Keep testing for a wall behind the crowd.
	for i in 8:
		var result := space.intersect_ray(ray)
		if result.is_empty(): return true
		if not result.collider.is_in_group("npc"): return false
		skip.append(result.rid)
		ray.exclude = skip
	return false


func _crawl(dt: float):
	# Probe both sides of the path at low frequency. The spider clings to
	# solid faces while its feet keep following the normal navigation route.
	probe_time -= dt
	if probe_time<=0.:
		probe_time = .14
		wall_normal = Vector2.ZERO
		if action=="" and velocity.length()>8. and on_piece==null:
			var side := velocity.normalized().orthogonal()*88.
			for sign_x in [-1.,1.]:
				var ray := PhysicsRayQueryParameters2D.create(global_position,global_position+side*sign_x,17,[get_rid()])
				var contact := get_world_2d().direct_space_state.intersect_ray(ray)
				if contact and contact.collider is StaticBody2D and absf(velocity.normalized().dot(contact.normal))<.47:
					wall_normal = contact.normal
					break
	wall_lift = move_toward(wall_lift,56. if wall_normal!=Vector2.ZERO else 0.,290.*dt)
	$Hitbox/Shape.position.y = -sprite.pixel_height*.5-wall_lift
	nameplate.position.y = -nameplate_height-height-wall_lift


func _chase(delta: float):
	if not is_instance_valid(player) or player.get("dead")==true:
		velocity = Vector2.ZERO
		return
	if action!="":
		var before := elapsed
		elapsed += delta
		if action=="windup":
			if elapsed>=windup:
				action = "active"
				elapsed = 0.
				terrain_attack()
				moves.release()
		else:
			moves.advance(before,elapsed)
			if elapsed>=duration and action!="": cancel()
		return
	if not _can_see_player(true):
		super._chase(delta)
		return
	_see_player_at()
	lost_timer = 0.
	var offset := last_seen-global_position
	var distance := (offset*ISO).length()
	aim = offset.normalized() if not offset.is_zero_approx() else Vector2.RIGHT
	var ready := distance<=aim_range and absf(height-float(player.height))<39. and on_piece==last_seen_piece
	if ready and wait<=0 and clear_path(last_seen):
		velocity = Vector2.ZERO
		_face(aim*2.)
		anim_action = "idle"
		origin = global_position
		mark = last_seen
		camouflage = 0.
		action = "windup"
		elapsed = 0.
		turn += 1
		moves.prepare()
		return
	if ready and distance<aim_range*.78 and wait>0 and clear_path(last_seen):
		velocity = Vector2.ZERO
		_face(aim*2.)
		anim_action = "idle"
		return
	var speed := chase_speed
	if kind=="skater" and terrain_kind=="rail":
		var street = get_tree().get_first_node_in_group("street_terrain")
		if street and root_timer<=0.:
			var rail: Dictionary = street.at(global_position,height)
			if rail.get("kind")=="rail" and rail.has("ends"):
				var start: Vector2 = street.world_center(rail.ends[0])
				var end: Vector2 = street.world_center(rail.ends[1])
				var along := start.direction_to(end)
				if absf(along.dot(aim))>.55:
					var exit := end if along.dot(aim)>0. else start
					if global_position.distance_to(exit)>32.:
						var line := Geometry2D.get_closest_point_to_segment(global_position,start,end)
						var next := line.move_toward(exit,speed*1.7*delta)
						var step := (next-global_position).limit_length(speed*1.7*delta)
						if _can_step(step) and not test_move(global_transform,step):
							velocity = step/maxf(delta,.001)
							moves.slide(step)
							_face(velocity)
							anim_action = "run"
							return
	elif wall_lift>0.:
		speed *= 1.3
	_move_to(last_seen,speed,delta,last_seen_piece)
	anim_action = "run"


func cancel():
	if kind=="armadillo" and action=="active" and moves.bounces>0:
		vulnerable = 1.5
	moves.finish()
	action = ""
	wait = cooldown
	elapsed = 0.
	velocity = Vector2.ZERO


func _use_ability(_m: float):
	if is_instance_valid(player) and not player.dead and not dead:
		_see_player_at()
		_set_state(State.CHASE)
		wait = 0.


func light_hit(colour: String, light: Node) -> Variant:
	var result = super.light_hit(colour,light)
	if kind=="chameleon" and not dead and frozen_time<=0 and emp_timer<=0 and action=="" and not (light and light.has_method("is_friendly") and light.is_friendly()):
		camouflage_color = LIGHT_COLORS.get(colour,Color.WHITE)
		camouflage = 4.
	return result


func hit(damage: float, point: Vector2, direction: Vector2, info := {}):
	if dead: return
	if kind=="bouncer" and action=="" and stagger_timer<=0 and armor_break_timer<=0 and aim.dot(direction.normalized())<-.42 and info.get("kind","bullet") in ["bullet","melee"]:
		damage *= .22
		moves.block_flash = .16
		info = info.duplicate()
		info.blocked = true
	if vulnerable>0: damage *= 1.55
	if kind=="armadillo" and action=="active" and armor_break_timer<=0:
		damage *= .55
		info = info.duplicate()
		info.blocked = true
	camouflage = 0.
	super.hit(damage,point,direction,info)


func stagger(seconds: float, push := Vector2.ZERO):
	if action!="": cancel()
	super.stagger(seconds,push)


func _go_down():
	cancel()
	moves.cleanup()
	if kind=="undertaker" and is_in_group("undertakers"): remove_from_group("undertakers")
	super._go_down()


func remember_fallen(npc):
	moves.remember(npc)


func _come_back():
	wait = 0.
	vulnerable = 0.
	camouflage = 0.
	bonus_scrap = 0
	turn = 0
	wall_lift = 0.
	wall_normal = Vector2.ZERO
	super._come_back()
	moves.setup(self)
