extends "res://scripts/npc_wander.gd"

const RISE := .92
const DIVE := .54 / Pace.MOVEMENT
const IMPACT := RISE+DIVE
const RADIUS := 162.0
const RANGE := 475.0
@export var dive_damage := 60.0
var diving := false
var elapsed := 0.0
var launch := Vector2.ZERO
var mark := Vector2.ZERO
var landing_height := 0.0
var lift := 0.0
var delay := .75


func _ready() -> void:
	super._ready()
	sprite.pose(self,0)


func _shoot() -> void:
	# Light bonuses can request a volley. Moth only dives.
	pass


func _use_ability(_m: float) -> void:
	if not diving and not dead and is_instance_valid(player) and not player.dead:
		_see_player_at()
		_set_state(State.CHASE)
		delay = 0


func _chase(delta: float) -> void:
	if dead:
		return
	if diving:
		_fly(delta)
		return
	delay -= delta
	if not _can_see_player(true):
		super._chase(delta)
		return
	_see_player_at()
	var offset := last_seen-global_position
	if offset.length()>RANGE or not player.is_in_group("player"):
		_move_to(last_seen,chase_speed,delta,last_seen_piece)
		anim_action = "run"
		return
	velocity = Vector2.ZERO
	_face(offset)
	if delay>0 or root_timer>0 or emp_timer>0:
		return
	launch = global_position
	mark = last_seen
	landing_height = player.height
	EnemyAudio.play(self,"moth_dive")
	diving = true
	elapsed = 0
	z_index = 8
	queue_redraw()


func _fly(delta: float) -> void:
	elapsed += delta
	var k := clampf((elapsed-RISE)/DIVE,0,1)
	var travel := k*k
	global_position = launch.lerp(mark,travel)
	var peak := 115+maxf(0,landing_height-height)
	lift = peak*smoothstep(0,RISE,elapsed)*(1-travel)+(landing_height-height-65)*travel
	queue_redraw()
	if elapsed>=IMPACT:
		_detonate()


func _detonate() -> void:
	EnemyAudio.play(self,"moth_blast")
	preload("res://scripts/effects/barrel_burst.gd").damage_barrels(self,mark,RADIUS,landing_height,dive_damage)
	var ground := mark-Vector2.DOWN*landing_height
	Explosion.blast(get_parent(),ground,RADIUS,0,Color("ff448d"),{},true)
	var victim := get_tree().get_first_node_in_group("player")
	if victim and not victim.dead and absf(victim.height-landing_height)<=36:
		var offset: Vector2 = victim.global_position-mark
		if (offset*Vector2(1,2)).length()<=RADIUS:
			var ray := PhysicsRayQueryParameters2D.create(mark,victim.global_position,17,[get_rid(),victim.get_rid()])
			if get_world_2d().direct_space_state.intersect_ray(ray).is_empty():
				victim.hit(dive_damage*Run.enemy_damage_mult(),victim.global_position-Vector2.DOWN*(90+victim.height),
					offset.normalized(),{"kind":"explosive","attacker":self,"knockback":310.0})
	if not dead:
		health = 0
		nameplate.health = 0
		_go_down()


func _update_animation(delta: float) -> void:
	_update_hit_feedback(delta)
	sprite.position.y -= lift
	$Hitbox.position.y = -height-lift
	nameplate.position.y = -nameplate_height-height-lift
	sprite.pose(self,delta)


func _go_down() -> void:
	if dead:
		return
	diving = false
	lift = 0
	sprite.hide()
	nameplate.hide()
	queue_redraw()
	super._go_down()


func stagger(seconds: float, push := Vector2.ZERO) -> void:
	if diving and elapsed<RISE:
		diving = false
		delay = 1
		lift = 0
		_update_height()
		queue_redraw()
	if not diving:
		super.stagger(seconds,push)


func _draw() -> void:
	if dead:
		return
	draw_set_transform(Vector2.UP*height,0,Vector2(1,.5))
	draw_circle(Vector2.ZERO,27,Color(0,0,0,.4))
	if not diving:
		return
	var k := clampf(elapsed/IMPACT,0,1)
	draw_set_transform(mark-global_position-Vector2.DOWN*landing_height,0,Vector2(1,.5))
	draw_circle(Vector2.ZERO,RADIUS,Color(1,.08,.35,.12+.24*k))
	draw_arc(Vector2.ZERO,RADIUS,0,TAU,64,Color("ff377a"),5,true)
	draw_arc(Vector2.ZERO,RADIUS*(1-k),0,TAU,64,Color("ffe591"),4,true)
	for i in 4:
		var dir := Vector2.from_angle(i*PI*.5)
		draw_line(dir*135,dir*175,Color.WHITE,4,true)
