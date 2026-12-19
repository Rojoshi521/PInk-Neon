extends "res://scripts/npc_wander.gd"

const RoundFX = preload("res://scripts/effects/clipper_round.gd")
const Burst = preload("res://scripts/effects/explosion.gd")
const HUES := ["red","orange","green","blue","purple","pink"]
var action := ""
var elapsed := 0.
var aim := 0.
var center_angle := 0.
var color_index := -1
var lock_cd := 5.
var sweep_cd := 12.
var volleys := 0
var sequence := 0
var lock_shield := 0.


func _ready():
	super._ready()
	hit_material.shader = preload("res://scripts/shaders/clipper.gdshader")
	_update_animation(0.)


func _update_animation(delta: float):
	_update_hit_feedback(delta)
	sprite.pose(self,delta)
	hit_material.set_shader_parameter("power",.9 if sprite.lock >= 0 else 0.)
	hit_material.set_shader_parameter("lock_color",LIGHT_COLORS[HUES[color_index]])
	hit_material.set_shader_parameter("heat",sprite.heat*(.72+.28*sin(sprite.clock*23.)))
	queue_redraw()


func _use_ability(_m: float):
	lock_cd = 0.


func _physics_process(delta: float):
	if not dead and frozen_time <= 0:
		var dt := delta*Run.enemy_time*(.25 if stasis_timer > 0 else 1.)
		lock_cd -= dt
		sweep_cd -= dt
		fire_timer -= dt
		if action != "" and state != State.CHASE:
			_set_state(State.CHASE)
	super._physics_process(delta)


func _chase(delta: float):
	if not is_instance_valid(player) or player.get("dead") == true:
		_begin("")
		return
	if action != "":
		_advance(delta)
		return
	if not _can_see_player(true):
		super._chase(delta)
		return
	_see_player_at()
	lost_timer = 0.
	var offset := player.global_position-global_position
	_face(offset)
	if offset.length() <= aim_range and fire_timer <= 0:
		aim = offset.angle()
		if sweep_cd <= 0 and emp_timer <= 0:
			_begin("warn")
		elif lock_cd <= 0 and emp_timer <= 0:
			_begin("lock")
		else:
			_begin("wind")
	elif offset.length() > keep_distance:
		_move_to(last_seen,chase_speed,delta,last_seen_piece)
	else:
		velocity = Vector2.ZERO


func _begin(next: String):
	if action == "locked":
		lock_shield = 0.
	if next in ["wind","warn","lock","hot"]:
		EnemyAudio.play(self,"clipper_"+next)
	action = next
	elapsed = 0.
	volleys = 0
	velocity = Vector2.ZERO
	match next:
		"lock":
			color_index = randi_range(0,5)
			lock_cd = 14.
		"locked":
			if color_index == 3:
				lock_shield = 100.
		"warn":
			center_angle = aim
			aim -= deg_to_rad(80.)
			sweep_cd = 24.
		"hot":
			nameplate.status = "OVERHEATED"
		"":
			nameplate.status = "!"
			fire_timer = 2.


func _advance(dt: float):
	elapsed += dt
	if action == "hot":
		if elapsed >= 3.5:
			_begin("")
			fire_timer = 0.
		return
	if action in ["warn","sweep"]:
		var u := clampf(elapsed/4.,0.,1.) if action == "sweep" else 0.
		aim = center_angle+deg_to_rad(160.*u-80.)
		_face(Vector2.from_angle(aim))
		if action == "warn":
			if elapsed >= 1.5:
				_begin("sweep")
			return
		while volleys < 20 and volleys*.2 < elapsed:
			for i in 6:
				_launch(i,_lane(i),true)
			volleys += 1
		if elapsed >= 4.:
			_begin("hot")
		return
	var offset := player.global_position-global_position
	if _can_see_player(true):
		aim = rotate_toward(aim,offset.angle(),dt*1.35)
		if action == "burst" and offset.length()>keep_distance:
			_see_player_at()
			_move_to(last_seen,chase_speed*.4,dt,last_seen_piece)
		else:
			velocity = Vector2.ZERO
	_face(Vector2.from_angle(aim))
	if action in ["wind","lock"]:
		if elapsed >= .8:
			_begin("burst" if action == "wind" else "locked")
		return
	var locked := action == "locked"
	var duration := 5. if locked else 3.
	var rate := 17.5 if locked and color_index == 1 else 10.
	while volleys/rate < minf(elapsed,duration):
		var index := color_index if locked else (sequence+sequence/6)%6
		var charged := volleys%6 == 5
		_launch(index,aim,charged)
		if locked and index == 4:
			_launch(index,aim-.15,false)
			_launch(index,aim+.15,false)
		volleys += 1
		sequence += 1
	if elapsed >= duration:
		_begin("")


func _lane(i: int) -> float:
	return aim+deg_to_rad((i-2.5)*5.)


func _launch(i: int, angle: float, charged: bool):
	EnemyAudio.play(self,"clipper_charged" if charged else "clipper",EnemyAudio.Lane.ATTACK,.05,.92+i*.033)
	var shot := RoundFX.new()
	var locked := action == "locked"
	var muzzle: Vector2 = sprite.origin()
	var floor_at := global_position+Vector2(muzzle.x,0)
	var dir := Vector2.from_angle(angle)
	var dist := maxf(90.,global_position.distance_to(player.global_position))
	var travel := global_position+dir*dist-floor_at
	shot.direction = travel.normalized()
	shot.height = height-muzzle.y
	shot.height_rate = (player.height+85.-shot.height)/maxf(60.,travel.length())
	shot.color = LIGHT_COLORS[HUES[i]]
	shot.speed = 770.
	shot.max_distance = 1040.
	shot.damage = shoot_damage*Run.enemy_damage_mult()*(1.+_damage_boost if buffs.has("gun") else 1.)
	if locked and i == 0:
		shot.damage *= 1.5
	shot.bounced = not (locked and i == 2)
	shot.explosive = locked and i == 5 and charged
	shot.info = {"kind":"bullet","attacker":self}
	if charged:
		shot.info.spectrum = HUES[i]
		shot.info.light_duration = .5 if action == "burst" else 1.
	for npc in get_tree().get_nodes_in_group("npc"):
		if confuse_timer > 0 and npc != self:
			continue
		shot.exclude.append(npc.get_rid())
		shot.exclude.append(npc.get_node("FeetHitbox").get_rid())
	get_parent().add_child(shot)
	shot.global_position = global_position+muzzle-Vector2.DOWN*height
	sprite.recoil = 1.
	sprite.flare = i


func hit(damage: float, point: Vector2, direction: Vector2, info := {}):
	var absorbed := minf(damage,lock_shield)
	lock_shield -= absorbed
	if absorbed>0.:
		var actor := get_tree().get_first_node_in_group("player")
		if actor and actor.get("impacts"):
			_impact_fx = actor.impacts
			_impact_fx.shield(self,point,direction,absorbed,lock_shield<=0.)
	if damage > absorbed:
		super.hit((damage-absorbed)*(1.3 if action == "hot" else 1.),point,direction,info)


func _draw():
	super._draw()
	draw_set_transform(Vector2.UP*height,0,Vector2.ONE)
	if action == "warn":
		for i in 6:
			var dir := Vector2.from_angle(_lane(i))
			var c: Color = LIGHT_COLORS[HUES[i]]
			draw_line(dir*48,dir*860,Color(c,.3+elapsed*.4),3.,true)
			draw_line(dir*48,dir*(48.+elapsed*530.),c,1.5,true)
	if lock_shield > 0:
		draw_circle(Vector2(0,-100),108,Color(.2,.6,1.,.17))
		draw_arc(Vector2(0,-100),108,0,TAU,64,LIGHT_COLORS.blue,3.,true)


func _go_down():
	_begin("")
	for i in 6:
		Burst.blast(get_parent(),global_position-Vector2(0,height+116)+Vector2.from_angle(i*TAU/6)*48.,51.,0.,LIGHT_COLORS[HUES[i]],{},true)
	super._go_down()


func _come_back():
	lock_cd = 5.
	sweep_cd = 12.
	super._come_back()
