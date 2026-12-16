extends "res://scripts/npc_wander.gd"
## Summoned NPCs stay out of the director's roster, drops and mastery count.
const NAMES := ["Cherry Bomb","Orange Rush","Blue Freeze","Grape Trap","Lime Aid","Bubble Pop"]
var fight
var flavor := 0
var life := 12.
var delay := 0.
var tell := 0.
var lock := Vector2.ZERO
var partner
var bubble_time := 0.
var bubble := Vector2.ZERO
var drift := Vector2.ZERO
var bounced := false
var rush := 0.
var granting
var launch_offset := Vector2.ZERO

func setup(controller,kind: int,wait: float) -> void:
	fight = controller
	flavor = kind
	delay = wait
	display_name = NAMES[flavor] if flavor>=0 else "Bubble Mine"
	max_health = 45. if flavor>=0 else 1.
	nameplate_height = 109
	use_artist_colors = true
	respawn_time = 0
	collision_layer = 0
	collision_mask = 17
	motion_mode = MOTION_MODE_FLOATING
	var rig = preload("res://scenes/characters/soda_can.tscn").instantiate()
	rig.name = "Sprite"
	rig.payload = maxi(0,kind)
	rig.tint = rig.FLAVORS[kind] if kind>=0 else rig.LIME
	rig.play_action("vend","s")
	rig.duration = 1.
	rig.visible = kind>=0
	add_child(rig)
	for layer in [0,2,8]:
		var shape := CollisionShape2D.new()
		shape.shape = RectangleShape2D.new()
		shape.shape.size = Vector2(43,70 if layer==2 else 30)
		if layer==0:
			shape.name = "FeetCollision"
			add_child(shape)
		else:
			var area := Area2D.new()
			area.name = "Hitbox" if layer==2 else "FeetHitbox"
			area.collision_layer = layer
			area.collision_mask = 0
			area.monitoring = false
			shape.name = "Shape"
			shape.position.y = -40 if layer==2 else 0
			area.add_child(shape)
			add_child(area)

func _ready() -> void:
	sprite.set_process(false)
	super._ready()
	_set_state(State.CHASE)
	nameplate.visible = flavor>=0
	if flavor>=0:
		launch_offset = fight.boss.global_position-global_position-Vector2(0,74)
		_launch()

func _launch() -> void:
	var f := clampf(sprite.elapsed/.55,0.,1.)
	var offset := launch_offset*(1.-f)-Vector2(0,110*sin(PI*f))
	sprite.position += offset
	sprite.rotation = TAU*f
	$Hitbox.position = offset
	$FeetHitbox.position = offset
	nameplate.visible = f>=1.

func _on_eliminated() -> void:
	queue_free()

func _exit_tree() -> void:
	if is_instance_valid(granting): granting.shield = 0.

func _update_animation(dt: float) -> void:
	_update_hit_feedback(dt)
	if sprite.action in ["walk","idle"]:
		sprite.action = "walk" if rush>0 or velocity.length_squared()>1. else "idle"
		sprite.facing = facing
	sprite._process(dt)
	if flavor>=0 and sprite.action=="vend": _launch()
	queue_redraw()

func _hurt(dmg: float,kind: String) -> void:
	if player.is_in_group("player") and not player.dead:
		player.hit(dmg*Run.enemy_damage_mult(),player.global_position,global_position.direction_to(player.global_position),{"attacker":self,"kind":kind})

func _chase(dt: float) -> void:
	if not is_instance_valid(fight) or not is_instance_valid(fight.boss) or fight.boss.dead:
		queue_free()
		return
	if flavor<0: return
	life -= dt
	if life<=0:
		queue_free()
		return
	if not is_instance_valid(player) or player.dead: return
	if bubble_time>0:
		bubble_time -= dt
		bubble += drift*dt
		var boundary: Vector2 = fight.to_local(bubble)
		if absf(boundary.x)+2*absf(boundary.y)>1370:
			if bounced: bubble_time = 0.
			else:
				bounced = true
				drift = bubble.direction_to(player.global_position)*255.
				bubble += drift*.075
		if bubble.distance_to(player.global_position)<56:
			_hurt(8,"bullet")
			bubble_time = 0.
	if rush>0:
		rush -= dt
		global_position = global_position.move_toward(lock,dt*1120)
		if global_position.distance_to(player.global_position)<76:
			_hurt(9,"melee")
			rush = 0.
		return
	delay -= dt
	if delay>0: return
	if tell>0:
		tell -= dt
		if tell<=0:
			delay = 2.5
			match flavor:
				0:
					if fight.tile(player)==fight.tile(self): _hurt(12,"explosive")
					queue_free()
				1: rush = .85
				2:
					if is_instance_valid(partner):
						if is_instance_valid(granting): granting.shield = 0.
						granting = partner
						partner.shield = 20.
				3: fight.zone(fight.tile_at(lock),"syrup",2.)
				4:
					if is_instance_valid(partner):
						partner.health = minf(partner.health+15,partner.max_health)
						partner.nameplate.health = partner.health
				5:
					bubble = global_position
					bounced = false
					drift = bubble.direction_to(lock)*255.
					bubble_time = 4.
		return
	if flavor==0 and fight.tile(player)!=fight.tile(self):
		_move_to(player.global_position,245.,dt,player.on_piece)
		return
	if flavor in [2,4]:
		partner = null
		for n in fight.summons:
			if n==self or not is_instance_valid(n) or n.dead: continue
			if not partner or n.health<partner.health: partner = n
		if not partner: return
	tell = [1.2,1.1,.6,1.3,2.,.9][flavor]
	lock = player.global_position
	sprite.play_action("cast",facing)
	sprite.cue = tell
	sprite.duration = tell+.25

func _draw() -> void:
	if flavor<0:
		draw_circle(Vector2(0,-height-43),39,Color("aaff5599"))
		draw_circle(Vector2(0,-height-43),39,Color("cbff69"),false,5)
		draw_circle(Vector2(-12,-height-57),10,Color.WHITE)
		return
	var col: Color = sprite.tint
	if bubble_time>0:
		draw_circle(to_local(bubble)-Vector2(0,37),25,Color(col,.6))
		draw_circle(to_local(bubble)-Vector2(0,37),25,col,false,4)
	if tell<=0 or not is_instance_valid(fight): return
	if flavor in [2,4] and is_instance_valid(partner):
		draw_dashed_line(Vector2(0,-40),to_local(partner.global_position)-Vector2(0,40),col,6,12)
	elif flavor in [0,3]:
		var p := global_position if flavor==0 else lock
		draw_polyline(fight.FloorArt.diamond(to_local(fight.world(fight.tile_at(p))),.96),col,6,true)
	else: draw_dashed_line(Vector2.ZERO,to_local(lock),col,6,17)
