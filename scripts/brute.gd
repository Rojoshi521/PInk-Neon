extends "res://scripts/npc_wander.gd"

const CONTACT := .38
const CYCLE := 1.15
const DURATION := 5.0
const BONUS := .35
@export var punch_damage := 18.0
@export var frenzy_cooldown := 13.0
var cooldown := 3.0
var frenzy := 0.0
var extra := 0.0
var bonus_bar := Node2D.new()
var capacity := 0.0
var swing := 0.0
var lead := 1.0
var strike_dir := Vector2.RIGHT


func _ready() -> void:
	super._ready()
	nameplate.add_child(bonus_bar)
	bonus_bar.draw.connect(_draw_bonus)
	nameplate.draw.connect(bonus_bar.queue_redraw)
	sprite.pose(self,0)


func _draw_bonus() -> void:
	if frenzy <= 0:
		return
	var width: float = nameplate.bar_width
	var left := -width*.5
	if extra > 0:
		bonus_bar.draw_rect(Rect2(left+width*(health-extra)/max_health,-4,width*extra/max_health,9),Color("5fffe3"))
	bonus_bar.draw_rect(Rect2(left,8,width*frenzy/DURATION,3),Color("ffb24d"))


func _use_ability(_m: float) -> void:
	if dead or frenzy > 0:
		return
	capacity = max_health*BONUS
	extra = capacity
	health += extra
	max_health += capacity
	nameplate.max_health = max_health
	nameplate.health = health
	frenzy = DURATION
	cooldown = frenzy_cooldown
	EnemyAudio.play(self,"brute_frenzy")
	_say("FRENZY","orange")


func _expire() -> void:
	health = maxf(0,health-extra)
	max_health -= capacity
	extra = 0
	capacity = 0
	frenzy = 0
	nameplate.max_health = max_health
	nameplate.health = health


func hit(damage: float, point: Vector2, direction: Vector2, info := {}) -> void:
	var before := health
	super.hit(damage,point,direction,info)
	extra = maxf(0,extra-maxf(0,before-health))


func _update_animation(delta: float) -> void:
	_update_hit_feedback(delta)
	if frenzy > 0:
		frenzy -= delta
		if frenzy <= 0:
			_expire()
	sprite.pose(self,delta)


func _reachable(radius: float) -> bool:
	if not _can_see_player(true) or absf(player.height-height) > 36:
		return false
	var offset := player.global_position-global_position
	if (offset*Vector2(1,1.55)).length() > radius:
		return false
	var ray := PhysicsRayQueryParameters2D.create(global_position,player.global_position,17,
		_target_exclusions())
	return get_world_2d().direct_space_state.intersect_ray(ray).is_empty()


func _chase(delta: float) -> void:
	cooldown -= delta
	if swing == 0:
		if cooldown <= 0 and _reachable(260):
			_use_ability(1)
		if not _reachable(111):
			if _can_see_player(true):
				_see_player_at()
				_move_to(last_seen,chase_speed,delta,last_seen_piece)
				anim_action = "run"
			else:
				super._chase(delta)
			return
		_see_player_at()
		strike_dir = (player.global_position-global_position).normalized()
		_face(strike_dir)
		lead *= -1
	velocity = Vector2.ZERO
	anim_action = "idle"
	var before := swing
	swing += delta*(1.65 if frenzy > 0 else 1.0)
	if before < CONTACT and swing >= CONTACT:
		EnemyAudio.play(self,"brute",EnemyAudio.Lane.ATTACK)
	if before < CONTACT and swing >= CONTACT and _reachable(124):
		var to_target := player.global_position-global_position
		if strike_dir.dot(to_target.normalized()) > .62:
			player.hit(punch_damage*Run.enemy_damage_mult(),player.global_position-Vector2(0,88+player.height),
				strike_dir,{"kind":"melee","attacker":self,"knockback":125.0})
	if swing >= CYCLE:
		swing = 0


func _shoot() -> void:
	# Light-triggered ranged volleys have no projectile for this melee enemy.
	pass


func stagger(seconds: float, push := Vector2.ZERO) -> void:
	swing = 0
	super.stagger(seconds,push)


func _teleport(light: Node) -> Node:
	swing = 0
	return super._teleport(light)


func _go_down() -> void:
	swing = 0
	_expire()
	super._go_down()


func _come_back() -> void:
	cooldown = 3
	super._come_back()
