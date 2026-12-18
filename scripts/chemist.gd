extends "res://scripts/npc_wander.gd"

const Glob = preload("res://scripts/effects/chemist_glob.gd")
const Sparks = preload("res://scripts/effects/sparks.gd")
enum Compound { PURPLE, ORANGE, CYAN, GREEN }
const COLORS := [Color("ed40ff"),Color("ff8a12"),Color("24efff"),Color("baff1b")]
var mix := []
var buff_left := 0.
var cocktail_cd := 3.5
var pressure_cd := 9.
var action := ""
var elapsed := 0.
var spit_target := Vector2.ZERO
var chemical := 0


func _ready() -> void:
	super._ready()
	sprite.pose(self,0.)


func _can_aim_walk() -> bool:
	return true


func _speed_mult() -> float:
	return super._speed_mult()*(1.6 if Compound.ORANGE in mix else 1.)


func hit(damage: float, point: Vector2, direction: Vector2, info := {}) -> void:
	if Compound.CYAN in mix:
		damage *= .6
	if action == "exhausted":
		damage *= 1.25
	super.hit(damage,point,direction,info)


func _update_animation(delta: float) -> void:
	_update_hit_feedback(delta)
	sprite.pose(self,delta)
	queue_redraw()


func _physics_process(delta: float) -> void:
	if not dead and frozen_time <= 0:
		var dt := delta*Run.enemy_time*(.25 if stasis_timer > 0 else 1.)
		if state == State.CHASE:
			cocktail_cd -= dt
			pressure_cd -= dt
		if buff_left > 0:
			if Compound.GREEN in mix:
				health = minf(max_health,health+max_health*.03*minf(dt,buff_left))
				nameplate.health = health
			buff_left = maxf(0.,buff_left-dt)
			if buff_left <= 0:
				mix.clear()
		if Compound.PURPLE in mix and fire_timer > 0:
			fire_timer -= .5*dt
		if action != "":
			_advance(dt)
	super._physics_process(delta)


func _chase(delta: float) -> void:
	if action != "":
		velocity = Vector2.ZERO
		return
	if emp_timer <= 0 and _can_see_player(true) and global_position.distance_to(player.global_position) <= aim_range:
		if pressure_cd <= 0:
			EnemyAudio.play(self,"chemist_pressure")
			_begin("pressure")
			return
		if cocktail_cd <= 0 and mix.is_empty():
			_begin("cocktail")
			return
	super._chase(delta)


func _begin(move: String) -> void:
	action = move
	elapsed = 0.
	velocity = Vector2.ZERO
	match move:
		"cocktail":
			cocktail_cd = 16.
			nameplate.status = "MIXING"
		"pressure":
			pressure_cd = 20.
			nameplate.status = "PRESSURE!"
		"exhausted":
			nameplate.status = "EXHAUSTED"
		"reflux":
			spit_target = player.global_position
			chemical = randi_range(0,3)
			_face(spit_target-global_position)


func _shoot() -> void:
	if action == "" and is_instance_valid(player):
		_begin("reflux")


func _use_ability(_m: float) -> void:
	pressure_cd = 0.


func _advance(dt: float) -> void:
	var before := elapsed
	elapsed += dt
	match action:
		"cocktail":
			if before < .46 and elapsed >= .46:
				EnemyAudio.play(self,"chemist_mix")
				var options := Compound.values()
				options.shuffle()
				mix = options.slice(0,2)
				buff_left = 7.
			if elapsed >= 1.:
				action = ""
		"pressure":
			if elapsed >= 1.5:
				EnemyAudio.play(self,"chemist_ring")
				_release()
				_begin("exhausted")
		"exhausted":
			if elapsed >= 2.:
				action = ""
		"reflux":
			if before < .46 and elapsed >= .46:
				EnemyAudio.play(self,"chemist_spit")
				_glob(spit_target,sprite.mouth,chemical,false)
			if elapsed >= .76:
				action = ""


func _glob(dest: Vector2, source: Vector2, index: int, radial: bool) -> void:
	var glob := Glob.new()
	glob.position = get_parent().to_local(dest)
	glob.origin = global_position+source-Vector2.DOWN*height-dest
	glob.lift = Walkable.level_height(get_tree(),dest,on_piece)[0]
	glob.tint = COLORS[index]
	glob.damage = 10. if radial else shoot_damage
	glob.radius = 84. if radial else 100.
	get_parent().add_child(glob)


func _release() -> void:
	for i in 8:
		var dir := Vector2.from_angle(i*TAU/8.)*Glob.ISO
		_glob(global_position+dir*262,Vector2(0,-80)+dir*31,i%4,true)
	var hero = get_tree().get_first_node_in_group("player")
	if hero and not hero.dead and absf(hero.height-height)<40.:
		var offset: Vector2 = hero.global_position-global_position
		if (offset/Glob.ISO).length() <= 155:
			hero.hit(30*Run.enemy_damage_mult(),hero.global_position-Vector2(0,hero.height+85),
				offset.normalized(),{"kind":"explosive","attacker":self,"knockback":480.})


func _draw() -> void:
	super._draw()
	if action == "pressure" and not dead:
		var t := clampf(elapsed/1.5,0,1)
		draw_set_transform(Vector2.UP*height,0,Glob.ISO)
		draw_circle(Vector2.ZERO,155,Color(1,.06,.18,.08+.23*t))
		draw_arc(Vector2.ZERO,155,0,TAU,56,Color("ff465e"),3,true)
		draw_arc(Vector2.ZERO,155*t,0,TAU,56,Color.WHITE,2,true)
		for i in 8:
			var dir := Vector2.from_angle(i*TAU/8.)
			draw_line(dir*162,dir*262,Color(COLORS[i%4],t),4,true)


func _go_down() -> void:
	action = ""
	mix.clear()
	for i in 4:
		var spill := Sparks.take(Sparks) as Sparks
		spill.position = position+Vector2(0,-height-95)
		spill.color = COLORS[i]
		spill.direction = Vector2.from_angle(i*PI*.5-.75)
		spill.life = .56
		get_parent().add_child(spill)
	super._go_down()


func _come_back() -> void:
	cocktail_cd = 3.5
	pressure_cd = 9.
	buff_left = 0.
	super._come_back()
