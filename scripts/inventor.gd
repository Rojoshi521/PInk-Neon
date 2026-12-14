extends "res://scripts/npc_wander.gd"

const Machine = preload("res://scenes/characters/invention.tscn")
const Serum = preload("res://scripts/effects/experimental_serum.gd")
const COOLDOWNS := {"factory":5.,"serum":7.,"reactor":9.}
var timers := {"factory":.35,"serum":2.3,"reactor":4.4}
var action := ""
var elapsed := 0.
var formula := 0
var model := 0
var machines := []
var placement := Vector2.ZERO
var landing_height := 0.


func _ready():
	super._ready()
	_update_animation(0.)


func _update_animation(delta: float):
	_update_hit_feedback(delta)
	sprite.pose(self,delta)


func _shoot():
	pass # All offense comes from his creations.


func _use_ability(_m: float):
	timers.factory = 0.


func _find_site() -> bool:
	var dir := global_position.direction_to(player.global_position)
	for angle in [0.,.83,-.83,1.55,-1.55,PI]:
		var offset := dir.rotated(angle)*Vector2(142,92)
		if offset.is_zero_approx() or test_move(global_transform,offset):
			continue
		var spot := global_position+offset
		var level := Walkable.level_height(get_tree(),spot,on_piece)
		if absf(level[0]-height)>8. or (on_piece != null and level[1] == null):
			continue
		if player.global_position.distance_to(spot)<65.:
			continue
		if machines.any(func(bot): return bot.global_position.distance_to(spot)<68.):
			continue
		placement = spot
		return true
	return false


func _chase(delta: float):
	if not is_instance_valid(player) or player.get("dead") == true:
		action = ""
		return
	machines = machines.filter(func(bot): return is_instance_valid(bot) and not bot.dead)
	for key in timers:
		timers[key] -= delta
	var seen := _can_see_player(true)
	if action == "" and not seen:
		super._chase(delta)
		return
	if seen:
		_see_player_at()
		lost_timer = 0.
	var offset := player.global_position-global_position
	if action != "":
		_advance(delta)
	elif offset.length() < aim_range and emp_timer <= 0.:
		if timers.factory <= 0 and machines.filter(func(bot): return bot.model != 3).size()<4 and _find_site():
			_begin("factory")
		elif timers.serum <= 0:
			_begin("serum")
		elif timers.reactor <= 0 and _find_site():
			_begin("reactor")
	if action == "reactor":
		velocity = Vector2.ZERO
	elif offset.length()<280.:
		_move_to(global_position-offset.normalized()*170.,chase_speed,delta,on_piece)
	elif offset.length()>keep_distance+90.:
		_move_to(last_seen,chase_speed,delta,last_seen_piece)
	else:
		velocity = Vector2.ZERO
		for bot in machines:
			if bot.model == 1 or bot.on_piece != on_piece:
				continue
			var cover: Vector2 = bot.global_position+player.global_position.direction_to(bot.global_position)*135.
			if cover.distance_to(global_position)>75. and cover.distance_to(player.global_position)>300.:
				_move_to(cover,chase_speed,delta,on_piece)
			break
	_face(offset)


func _begin(key: String):
	action = key
	elapsed = 0.
	timers[key] = COOLDOWNS[key]
	if key == "serum":
		formula = randi_range(0,2)
		placement = player.global_position
		landing_height = player.height
	else:
		model = 3 if key == "reactor" else randi_range(0,2)


func _advance(delta: float):
	var before := elapsed
	elapsed += delta
	if before < .56 and elapsed >= .56:
		EnemyAudio.play(self,"inventor_"+action)
		if action == "serum":
			var pool := Serum.new()
			pool.formula = formula
			pool.lift = landing_height
			pool.origin = global_position+sprite.hand-Vector2.DOWN*height-placement
			pool.position = get_parent().to_local(placement)
			get_parent().add_child(pool)
		else:
			var bot = Machine.instantiate()
			bot.model = model
			bot.player = player
			bot.position = get_parent().to_local(placement)
			bot.on_piece = on_piece
			bot.sprite_origin = global_position+sprite.hand-placement
			get_parent().add_child(bot)
			machines.append(bot)
	if elapsed >= 1.:
		action = ""
		elapsed = 0.


func _go_down():
	action = ""
	elapsed = 0.
	for bot in machines:
		if is_instance_valid(bot) and not bot.dead:
			bot.shutdown = true
			bot._go_down()
	machines.clear()
	super._go_down()


func _come_back():
	timers = {"factory":.35,"serum":2.3,"reactor":4.4}
	super._come_back()


func _exit_tree():
	for bot in machines:
		if is_instance_valid(bot):
			bot.queue_free()
