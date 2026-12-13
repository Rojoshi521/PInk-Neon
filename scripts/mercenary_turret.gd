extends "res://scripts/npc_wander.gd"
## Shares NPC hitboxes, status effects and targeting. Never a round objective.
var boot := 0.0


func _ready() -> void:
	super._ready()
	_update_height()
	_set_state(State.CHASE)
	fire_timer = .95
	_update_animation(0)


func _chase(delta: float) -> void:
	boot = minf(1,boot+delta*2)
	if not _can_see_player(true) or global_position.distance_to(player.global_position) > aim_range:
		fire_timer = maxf(.35,fire_timer)
		return
	_face(player.global_position-global_position)
	fire_timer -= delta
	if fire_timer <= 0:
		sprite.pose(self,0)
		_shoot()
		sprite.kick = 1
		fire_timer = fire_interval_min


func _muzzle_offset() -> Vector2:
	return sprite.muzzle


func _update_animation(delta: float) -> void:
	_update_hit_feedback(delta)
	sprite.pose(self,delta)


func stagger(seconds: float, _push := Vector2.ZERO) -> void:
	super.stagger(seconds,Vector2.ZERO)


func _teleport(_light: Node) -> Node:
	return null


func _use_ability(_m: float) -> void:
	pass


func _on_eliminated() -> void:
	# Shut down without loot, respawn or notifying the round director.
	create_tween().tween_interval(.65).finished.connect(queue_free)
