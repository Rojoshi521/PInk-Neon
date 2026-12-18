extends "res://scripts/npc_wander.gd"
## Keep normal hit, death, navigation and status handling for both event targets.
const Art = preload("res://scripts/map/city_art.gd")
const DOG = preload("res://art/gridlock.png")
const SIGNAL := [Color("ff395e"),Color("ffbc32"),Color("67ff66")]
var truck := false
var destination := Vector2.ZERO
var phase := 0
var left := 1.6
var axis := Vector2.RIGHT
var marks := []
var age := 0.
var tagged := false
var body := Sprite2D.new()
var lights := Node2D.new()
var bonus_scrap := 0


func configure(cargo: bool, goal: Vector2):
	truck = cargo
	destination = goal
	display_name = "Armored Convoy" if truck else "Gridlock"
	max_health = 190.+Run.round_num*13 if truck else 660.+Run.round_num*65
	nameplate_height = 238 if truck else 308
	is_elite = not truck
	# The convoy contract is banked on destruction, never folded into a pickup.
	bonus_scrap = 0 if truck else 65


func _ready():
	super()
	_set_state(State.CHASE)
	sprite.add_child(body)
	if truck:
		Art.skin(body,"truck",310)
	else:
		body.texture = DOG
		body.offset.y = -DOG.get_height()*.42
		body.scale = Vector2.ONE*.30
		body.material = hit_material
	body.add_child(lights)
	lights.draw.connect(_lights)
	nameplate.name_text = display_name


func _lights():
	if truck:
		for side in [-1,1]:
			var pos := Vector2(side*35,-274)
			var tint := SIGNAL[1] if sin(age*14)*side>0 else Color("db4535")
			lights.draw_circle(pos,25,Color(tint,.26))
			lights.draw_rect(Rect2(pos-Vector2(16,6),Vector2(32,12)),tint)
	elif phase in [1,2,3]:
		var offset := body.offset-Vector2(DOG.get_size())*.5
		var head: Vector2 = [Vector2(707,355),Vector2(972,230),Vector2(1246,405)][phase-1]
		var color: Color = SIGNAL[phase-1]
		for side in [-1,1]:
			var at := offset+head+Vector2(58*side,0)
			if body.flip_h: at.x = -at.x
			lights.draw_circle(at,79+sin(age*20)*14,Color(color,.27))
			lights.draw_circle(at,19,Color.WHITE)
			lights.draw_line(at-Vector2(83,0),at+Vector2(83,0),Color(color,.85),9)


func _chase(delta: float):
	if not is_instance_valid(player) or dead:
		return
	age += delta
	if truck:
		_move_to(destination,118.,delta)
		body.flip_h = velocity.x<0
		if age>14. or (age>4. and global_position.distance_to(destination)<48):
			get_tree().call_group("run_director","on_convoy_escape",self)
			queue_free()
		return
	var dist := global_position.distance_to(player.global_position)
	var furious := health<max_health*.5
	left -= delta
	if phase==0:
		_move_to(player.global_position,285. if furious else 230.,delta,player.get("on_piece"))
		body.flip_h = player.global_position.x<global_position.x
		if left<=0 and dist<1050 and absf(height-player.height)<52:
			phase = 1
			left = 1.45
			marks.clear()
			MenuAudio.play("denied")
	elif phase==1:
		velocity = Vector2.ZERO
		if marks.size()<(3 if furious else 2) and left<1.46-marks.size()*.38:
			marks.append(player.global_position-Vector2(0,player.height))
		if left<=0:
			for pos in marks:
				if ((player.global_position-Vector2(0,player.height)-pos)*Vector2(1,2)).length()<164:
					_strike(15.)
					break
			phase = 2
			left = 1.1
			axis = global_position.direction_to(player.global_position)
			if axis.is_zero_approx(): axis = Vector2.RIGHT
			body.flip_h = axis.x<0
			MenuAudio.play("tune")
	elif phase==2:
		if left<=0:
			phase = 3
			left = .56
			tagged = false
			MenuAudio.play("beacon")
	elif phase==3:
		velocity = axis*1610.*_speed_mult()
		_keep_off_ledges(delta)
		var blocked := move_and_slide()
		_update_height()
		if not tagged and dist<122 and absf(height-player.height)<52:
			_strike(23.)
			tagged = true
		if left<=0 or blocked:
			phase = 4
			left = 1.05
			velocity = Vector2.ZERO
	elif left<=0:
		phase = 0
		left = 1.2 if furious else 2.2
	queue_redraw()


func _strike(amount: float):
	player.hit(amount*Run.enemy_damage_mult(),player.global_position-Vector2(0,player.height+85),axis,{"kind":"melee","attacker":self,"source_name":"Gridlock"})


func _update_animation(delta: float):
	_update_hit_feedback(delta)
	lights.queue_redraw()
	body.position.y = -absf(sin(age*9.))*minf(velocity.length()*.032,14.)
	if not truck:
		body.rotation = (-1 if body.flip_h else 1)*(.09 if phase==3 else -.05 if phase==2 else 0.)
		body.modulate = Color(1,.84,.85) if phase==1 else Color.WHITE


func _draw():
	super()
	draw_set_transform(Vector2.ZERO)
	if dead or truck:
		return
	if phase==1 or (phase==2 and left>.85):
		for mark in marks:
			draw_set_transform(to_local(mark),0,Vector2(1,.5))
			draw_circle(Vector2.ZERO,164,Color(SIGNAL[0],.24 if phase==1 else .82))
			draw_circle(Vector2.ZERO,164,SIGNAL[0],false,6,true)
			draw_circle(Vector2.ZERO,164*clampf(1.-left/1.45,0.,1.),Color.WHITE,false,3,true)
	elif phase in [2,3]:
		draw_set_transform(Vector2(0,-height),axis.angle())
		var length := 900. if phase==2 else left*1610.
		draw_rect(Rect2(0,-104,length,208),Color(SIGNAL[phase-1],.21))
		for s in [-104,104]:
			draw_line(Vector2(0,s),Vector2(length,s),SIGNAL[phase-1],5,true)
		for i in 6:
			var at := Vector2(length*(i+.5)/6.,0)
			draw_polyline([at+Vector2(-32,-55),at,at+Vector2(-32,55)],SIGNAL[phase-1],8,true)
	draw_set_transform(Vector2.ZERO)
