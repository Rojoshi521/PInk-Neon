extends "res://scripts/npc_wander.gd"

const Pickup = preload("res://scripts/run/scrap_pickup.gd")
const ISO := Vector2(1,.5)
const PINK := Color("ff338e")
var model := 0
var shutdown := false
var sprite_origin := Vector2.ZERO
var age := 0.
var pulse := 0
var wave_hit := false
var kick := 0.
var guard: Node2D


func _ready():
	display_name = ["Zapper","Crawler","Bulwark","Prototype"][model]
	max_health = [40.,35.,60.,80.][model]
	chase_speed = 275.
	super._ready()
	_update_height()
	_set_state(State.CHASE)
	fire_timer = .4
	_update_animation(0.)


func _update_animation(delta: float):
	_update_hit_feedback(delta)
	kick = maxf(0.,kick-delta*4.)
	sprite.pose(self,delta)
	queue_redraw()


func _use_ability(_m: float):
	fire_timer = 0.


func _new_bullet() -> Bullet:
	return Zap.new()


func _muzzle_offset() -> Vector2:
	return Vector2(0,-64)


func _chase(delta: float):
	age += delta
	if age < .5:
		return
	if model == 3:
		_reactor()
		return
	if not is_instance_valid(player) or player.get("dead") == true:
		return
	var offset := player.global_position-global_position
	_face(offset)
	fire_timer -= delta
	match model:
		0:
			if fire_timer <= 0 and offset.length()<aim_range and _can_see_player(true):
				_shoot()
				kick = 1.
				fire_timer = fire_interval_min
		1:
			if offset.length()>75. or absf(height-player.height)>35.:
				_see_player_at()
				_move_to(last_seen,chase_speed,delta,last_seen_piece)
			else:
				velocity = Vector2.ZERO
				if fire_timer <= 0 and _can_see_player(true):
					EnemyAudio.play(self,"crawler")
					var dmg := 8.*Run.enemy_damage_mult()*(1.+_damage_boost if buffs.has("gun") else 1.)
					player.hit(dmg,player.global_position-Vector2.DOWN*(height+30),offset.normalized(),{"kind":"melee","attacker":self})
					kick = 1.
					fire_timer = .95
		2:
			if fire_timer <= 0:
				fire_timer = .25
				var previous_guard := guard
				guard = null
				for ally in get_tree().get_nodes_in_group("npc"):
					if ally == self or ally.dead or absf(ally.height-height)>40. or ally.global_position.distance_to(global_position)>330.:
						continue
					ally.buffs["bulwark"] = .35
					if not guard or ally.is_elite:
						guard = ally
				if guard and guard != previous_guard:
					EnemyAudio.play(self,"bulwark",EnemyAudio.Lane.SPECIAL,.8)


func _reactor():
	var t := age-.5
	var count := mini(3,int(t/2.))
	if count > pulse:
		EnemyAudio.play(self,"reactor_wave")
		pulse = count
		wave_hit = false
		kick = 1.
	var valid: bool = is_instance_valid(player) and player.is_in_group("player") and not player.dead and absf(player.height-height)<38.
	var d: float = ((player.global_position-global_position)/ISO).length() if valid else INF
	var wave := (t-pulse*2.)*310.
	if pulse > 0 and wave <= 435 and not wave_hit and absf(d-wave)<38.:
		wave_hit = true
		if player.dash_timer <= 0 and player._vault_lift < 15:
			player.hit(15.*Run.enemy_damage_mult(),player.global_position-Vector2.DOWN*height,Vector2.ZERO,{"kind":"explosive","attacker":self})
	if t >= 7.5:
		EnemyAudio.play(self,"reactor_blast")
		Explosion.blast(get_parent(),global_position-Vector2.DOWN*height,250.,0.,PINK,{},true)
		if d <= 250.:
			player.hit(35.*Run.enemy_damage_mult(),player.global_position-Vector2.DOWN*height,Vector2.ZERO,{"kind":"explosive","attacker":self})
		shutdown = true
		_go_down()


func _draw():
	super._draw()
	if dead:
		return
	var p := Vector2.UP*height
	if model == 2 and is_instance_valid(guard) and not guard.dead:
		draw_set_transform(p,0,Vector2.ONE)
		var to := guard.global_position-global_position
		draw_line(Vector2.UP*35,to+Vector2.UP*60,Color(PINK,.6),3.)
		draw_arc(to+Vector2.UP*73,84,0,TAU,40,Color(PINK,.62),3.)
	if model == 3 and pulse > 0:
		draw_set_transform(p,0,ISO)
		var radius := (age-.5-pulse*2.)*310.
		if radius>0 and radius<435:
			draw_arc(Vector2.ZERO,radius,0,TAU,80,Color(PINK,.5),16.)
			draw_arc(Vector2.ZERO,radius,0,TAU,80,Color.WHITE,3.)
		if pulse == 3:
			draw_circle(Vector2.ZERO,250,Color(PINK,.2+.1*sin(age*21)))
			draw_arc(Vector2.ZERO,250,0,TAU,60,PINK,4.)


func _on_eliminated():
	if not shutdown and model != 3 and _death_info.get("player",false):
		var pickup := Pickup.new()
		pickup.value = 2
		pickup.player = get_tree().get_first_node_in_group("player")
		pickup.position = position
		pickup.lift = height
		get_parent().add_child(pickup)
	create_tween().tween_interval(.65).finished.connect(queue_free)


class Zap extends Bullet:
	func _ready():
		info["lab_slow"] = .22
		super._ready()
