extends "res://scripts/npc_wander.gd"

const Portable = preload("res://scripts/effects/portable_light.gd")
const Drone = preload("res://scripts/effects/seer_drone.gd")
const Orb = preload("res://scripts/effects/seer_orb.gd")
const ISO := Vector2(1,.5)
const RADIUS := 720.
const SUN := Color("ffc74a")
var drones := []
var next_eye := 0
var action := ""
var hue := "pink"
var radiance := 0.
var gesture := 0.
var revelation_cd := 5.
var prediction_cd := 9.
var cast_left := 0.
var marks: Array[Vector2] = []
var mark_height := 0.
var columns := 0.
var pulse := 0.
var pulse_origin := Vector2.ZERO
var rapid := 1.


func _ready():
	super._ready()
	for i in 2:
		var eye := Drone.new()
		eye.orange = i == 1
		drones.append(eye)
		add_child(eye)
	fire_timer = .8
	_update_animation(0.)


func blind() -> bool:
	return drones.size() < 2 or (drones[0].health <= 0 and drones[1].health <= 0)


func _sees_invisible() -> bool:
	return not blind()


func lost_drone():
	if blind():
		action = ""
		gesture = 0.
		velocity = Vector2.ZERO
		fire_timer = .7
		if not dead:
			EnemyAudio.play(self,"seer_blind")
			_say("BLINDED","pink")
	if columns <= 0.:
		marks.resize(mini(marks.size(),0 if blind() else 2))


func hit(damage: float, point: Vector2, direction: Vector2, info := {}):
	super.hit(damage*1.25 if blind() else damage,point,direction,info)


func _physics_process(delta: float):
	if not dead and frozen_time <= 0:
		var dt := delta*Run.enemy_time*(.25 if stasis_timer > 0 else 1.)
		for eye in drones:
			eye.advance(dt)
		_advance(dt)
		if blind() and state != State.CHASE:
			_set_state(State.CHASE)
	super._physics_process(delta)


func _chase(delta: float):
	if blind() or action != "":
		nameplate.status = "?" if blind() else "!"
		velocity = Vector2.ZERO
		return
	if not _can_see_player(true):
		super._chase(delta)
		return
	nameplate.status = "!"
	_see_player_at()
	lost_timer = 0.
	var offset := player.global_position-global_position
	if offset.length() > keep_distance:
		_move_to(last_seen,chase_speed,delta,last_seen_piece)
	else:
		velocity = Vector2.ZERO
	_face(offset)
	if offset.length() > aim_range or emp_timer > 0:
		return
	if revelation_cd <= 0:
		_begin("reveal")
	elif prediction_cd <= 0 and columns <= 0:
		_begin("predict")
	elif fire_timer <= 0:
		_shoot()


func _shoot():
	if blind() or not is_instance_valid(player) or action != "":
		return
	if drones[next_eye].health <= 0:
		next_eye = 1-next_eye
	var eye = drones[next_eye]
	next_eye = 1-next_eye
	fire_timer = fire_interval_min/(rapid if buffs.has("seer_haste") else 1.)
	gesture = 1.
	eye.flash = .3
	var from: Vector2 = eye.global_position-Vector2.DOWN*eye.lift
	var dmg := shoot_damage*(1.+_damage_boost if buffs.has("gun") else 1.)*Run.enemy_damage_mult()
	EnemyAudio.at(self,from,"seer_orb" if eye.orange else "seer_bolt",EnemyAudio.Lane.ATTACK)
	if eye.orange:
		var orb := Orb.new()
		get_parent().add_child(orb)
		orb.global_position = player.global_position
		orb.origin = from-orb.global_position
		orb.lift = player.height
		orb.damage = dmg*1.5
		return
	var bolt := Bullet.new()
	var path: Vector2 = player.global_position-eye.global_position
	bolt.direction = path.normalized()
	bolt.height = eye.lift
	bolt.height_rate = (player.height+85.-eye.lift)/maxf(1.,path.length())
	bolt.color = eye.tint
	bolt.speed = 960.
	bolt.width = 2.5
	bolt.damage = dmg
	bolt.info = {"kind":"bullet","attacker":self}
	for npc in get_tree().get_nodes_in_group("npc"):
		bolt.exclude.append(npc.get_rid())
		bolt.exclude.append(npc.get_node("FeetHitbox").get_rid())
	get_parent().add_child(bolt)
	bolt.global_position = from


func _begin(spell: String):
	EnemyAudio.play(self,"seer_"+spell)
	if blind() or dead or action != "":
		return
	action = spell
	velocity = Vector2.ZERO
	gesture = 0.
	if spell == "reveal":
		hue = LIGHT_COLORS.keys().pick_random()
		cast_left = .95
		revelation_cd = 18.
	else:
		prediction_cd = 14.
		cast_left = 1.5
		mark_height = player.height
		var step: Vector2 = (player.velocity/ISO).limit_length(400.)*.38
		if step.length() < 115.:
			step = (step.normalized() if step.length() > 1. else Vector2.RIGHT)*115.
		marks.clear()
		for i in (3 if drones[0].health and drones[1].health else 2):
			marks.append(player.global_position+step*ISO*i)


func _advance(dt: float):
	gesture = maxf(0.,gesture-dt*3.)
	revelation_cd -= dt
	prediction_cd -= dt
	fire_timer -= dt
	radiance = maxf(0.,radiance-dt)
	pulse = maxf(0.,pulse-dt)
	if columns > 0:
		columns = maxf(0.,columns-dt)
		if columns == 0:
			marks.clear()
	if action == "":
		return
	cast_left -= dt
	if cast_left > 0:
		return
	if action == "reveal":
		_reveal()
	else:
		EnemyAudio.play(self,"seer_hit")
		columns = .42
		if is_instance_valid(player) and not player.dead and absf(player.height-mark_height)<40.:
			for spot in marks:
				if ((player.global_position-spot)/ISO).length() <= 92.:
					player.hit(24.*Run.enemy_damage_mult(),player.global_position-Vector2(0,mark_height+70),Vector2.ZERO,{"kind":"explosive","attacker":self})
					break
	action = ""
	fire_timer = .65


func _use_ability(m: float):
	rapid = 1.+m
	buffs["seer_haste"] = 8.
	EnemyAudio.play(self,"seer_rapid")
	_say("RAPID FIRE","purple")


func light_hit(colour: String, light: Node) -> Variant:
	# Do not immediately teleport again upon landing in the converted zone.
	if colour == "green" and hue == "green" and radiance > 7.:
		return null
	return super.light_hit(colour,light)


func _reveal():
	pulse_origin = global_position-Vector2.DOWN*height
	pulse = .75
	radiance = 8.
	var nearby := []
	for lamp in get_tree().get_nodes_in_group("light_fixture"):
		if not lamp.has_method("force_colour") or not lamp.is_lit() or lamp.is_broken() or lamp.is_friendly():
			continue
		if lamp is Portable:
			continue
		if ((lamp.zone_center()-global_position)/ISO).length() <= RADIUS:
			lamp.force_colour(hue,8.)
			nearby.append(lamp)
	if hue != "green":
		light_hit(hue,null)
		return
	var nav := get_world_2d().navigation_map
	if NavigationServer2D.map_get_iteration_id(nav) == 0:
		return
	nearby.shuffle()
	for lamp in nearby:
		var spot := NavigationServer2D.map_get_closest_point(nav,lamp.zone_center())
		if spot.distance_to(lamp.zone_center()) < 100. and spot.distance_to(global_position)>80.:
			_flash(global_position)
			global_position = spot
			on_piece = null
			_update_height()
			_flash(spot)
			empowered = false
			buffs.erase("light")
			break


func _update_animation(delta: float):
	_update_hit_feedback(delta)
	sprite.pose(self,delta)
	for eye in drones:
		if dead:
			eye.rebuild -= delta
		eye.orbit(self,sprite.clock,delta)
	queue_redraw()


func _draw():
	super._draw()
	if dead:
		return
	if pulse > 0:
		draw_set_transform(pulse_origin-global_position,0,ISO)
		for i in 3:
			var r := RADIUS*(1.-pulse/.75-i*.075)
			if r > 0:
				draw_arc(Vector2.ZERO,r,0,TAU,96,Color(LIGHT_COLORS[hue],pulse),6.,true)
	for spot in marks:
		var p := spot-global_position-Vector2.DOWN*mark_height
		draw_set_transform(p,0,ISO)
		draw_circle(Vector2.ZERO,92,Color(SUN,.18))
		draw_arc(Vector2.ZERO,92.,0,TAU,64,SUN,3.,true)
		draw_arc(Vector2.ZERO,38.,0,TAU,48,SUN,4.,true)
		for i in 12:
			var v := Vector2.from_angle(i*TAU/12+cast_left)
			draw_line(v*48,v*69,SUN,4.,true)
		if columns > 0:
			draw_set_transform(p,0,Vector2.ONE)
			for w in [130.,66.,24.]:
				draw_line(Vector2.ZERO,Vector2.UP*460,Color(SUN.lightened(1.-w/130.),columns*24/w),w,true)
		else:
			draw_arc(Vector2.ZERO,maxf(1.,92*cast_left/1.5),0,TAU,48,Color.WHITE,2.,true)


func _go_down():
	action = ""
	marks.clear()
	for eye in drones:
		if eye.health > 0:
			eye.health = 0.
			eye.rebuild = 8.
			eye.set_deferred("collision_layer",0)
	super._go_down()


func _come_back():
	for eye in drones:
		eye.restore()
	revelation_cd = 5.
	prediction_cd = 9.
	radiance = 0.
	pulse = 0.
	columns = 0.
	super._come_back()
