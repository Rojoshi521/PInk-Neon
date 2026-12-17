extends "res://scripts/npc_wander.gd"

const FUSE := .78
const RADIUS := 142.0
@export var blast_damage := 34.0
var armed := false
var timer := 0.0
var lifetime := 0.0


func _ready() -> void:
	super._ready()
	_update_height()
	_set_state(State.CHASE)
	_update_animation(0)


func _in_reach(radius: float) -> bool:
	if not is_instance_valid(player) or player.dead or absf(player.height-height) > 36:
		return false
	if ((player.global_position-global_position)*Vector2(1,2)).length() > radius:
		return false
	var ray := PhysicsRayQueryParameters2D.create(global_position,player.global_position,17,
		_target_exclusions())
	return get_world_2d().direct_space_state.intersect_ray(ray).is_empty()


func _chase(delta: float) -> void:
	velocity = Vector2.ZERO
	lifetime += delta
	if armed:
		timer += delta
		if timer >= FUSE:
			_detonate()
		return
	if lifetime > 12:
		_go_down()
		return
	if not is_instance_valid(player) or player.dead or player.get("invisible") == true:
		return
	if _in_reach(96):
		EnemyAudio.play(self,"dog_warn")
		armed = true
		nameplate.status = "!"
		return
	_see_player_at()
	_move_to(last_seen,chase_speed,delta,last_seen_piece)
	_face(velocity if velocity.length_squared() > 1 else last_seen-global_position)


func _detonate() -> void:
	EnemyAudio.play(self,"dog_blast")
	preload("res://scripts/effects/barrel_burst.gd").damage_barrels(self,global_position,RADIUS,height,blast_damage)
	var center := global_position-Vector2.DOWN*height
	Explosion.blast(get_parent(),center,RADIUS,0,Color("ffad36"),{},true)
	if _in_reach(RADIUS):
		player.hit(blast_damage*Run.enemy_damage_mult(),player.global_position-Vector2(0,90+player.height),
			player.global_position-global_position,{"kind":"explosive","attacker":self,"knockback":245.0})
	_go_down()


func _update_animation(delta: float) -> void:
	_update_hit_feedback(delta)
	sprite.pose(self,delta)
	queue_redraw()


func _draw() -> void:
	super._draw()
	if armed and not dead:
		var k := clampf(timer/FUSE,0,1)
		draw_set_transform(Vector2(0,-height),0,Vector2(1,.5))
		draw_circle(Vector2.ZERO,RADIUS,Color(1,.08,.3,.14+k*.25))
		draw_arc(Vector2.ZERO,RADIUS,0,TAU,56,Color("ff226c"),5,true)
		draw_arc(Vector2.ZERO,RADIUS*(1-k),0,TAU,56,Color("ffeb69"),4,true)


func _on_eliminated() -> void:
	armed = false
	sprite.hide()
	nameplate.hide()
	queue_redraw()
	create_tween().tween_interval(.12).finished.connect(queue_free)


func _use_ability(_m: float) -> void:
	pass


func _shoot() -> void:
	pass
