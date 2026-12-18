extends Node2D
## Only a committed player attack advances the counters. Secondary hits never fire another volley.
const Bullet = preload("res://scripts/effects/bullet.gd")
const Blast = preload("res://scripts/effects/explosion.gd")
const GOLD := Color("ffce46")
@onready var p = get_parent()
var echoes := []
var twin: Sprite2D
var volley := 0
var gravity := 0
var satellite := 12.
var debt := 0.
var light_tick := 0.
var clock := 0.
var beam := 0.
var target := Vector2.ZERO


func _ghost(source: Node2D, at: Vector2, seconds: float, ally := false) -> Sprite2D:
	var image := Sprite2D.new()
	if source is AnimatedSprite2D and source.sprite_frames:
		image.texture = source.sprite_frames.get_frame_texture(source.animation,source.frame)
		image.scale = source.scale
		image.flip_h = source.flip_h
		image.offset = source.offset
	elif source is Sprite2D:
		image.texture = source.texture
		image.scale = source.scale
	if not image.texture:
		image.texture = p.sprite.sprite_frames.get_frame_texture(p.sprite.animation,p.sprite.frame)
		image.scale = p.sprite.scale
	image.modulate = Color("66ffb9aa") if ally else Color("ffde70a0")
	image.z_index = 2
	image.top_level = true
	add_child(image)
	image.global_position = at
	if seconds > 0:
		echoes.append({"image":image,"life":seconds,"ally":ally,"cd":0.})
	return image


func dash() -> void:
	if "gold_afterimage" in Run.gold:
		_ghost(p.sprite,p.sprite.global_position,3.)


func _bolt(origin: Vector2, dir: Vector2, dmg: float, foe = null):
	var b := Bullet.take(Bullet) as Bullet
	b.height = 100+p.height
	b.direction = dir
	b.speed = 1850
	b.max_distance = 1400
	b.damage = dmg
	b.color = GOLD
	b.info = {"player":true,"kind":"spectral","effect":"parasite" if foe else "bullet_heaven"}
	b.exclude = [p.get_rid(),p.hitbox.get_rid(),p.feet_hitbox.get_rid()]
	b.seeking = foe
	p.get_parent().add_child(b)
	b.global_position = origin-Vector2.DOWN*b.height
	return b


func _copy(at: Vector2, dir: Vector2, damage: float, effect: String) -> void:
	if Run.character == "hotwire":
		for foe in get_tree().get_nodes_in_group("npc"):
			var diff: Vector2 = foe.global_position-at
			if p.passives._hostile(foe) and diff.length() <= p.weapon_range() and absf(dir.angle_to(diff)) <= deg_to_rad(40) and p.trio._clear(at,foe):
				foe.hit(damage,foe.global_position-Vector2(0,100+foe.height),dir,{"player":true,"kind":"spectral","effect":effect})
		return
	var b = _bolt(at,dir,damage)
	b.info.effect = effect
	b.max_distance = p.weapon_range()
	if Run.character == "swarm":
		b.seeking = p.trio.nearest(at,dir,b.max_distance)
		b.info.stinger = true
	elif Run.character == "highscore":
		b.info.pixel = true


func attack(dir: Vector2, dmg: float) -> void:
	if Run.gold.is_empty():
		return
	if "bullet_heaven" in Run.gold:
		volley += 1
	if "black_hole" in Run.gold:
		gravity += 1
	if volley == 5:
		volley = 0
		for i in 12:
			_bolt(p.global_position,dir.rotated(i*TAU/12),dmg*.6)
	if gravity == 10:
		gravity = 0
		var well = preload("res://scripts/effects/singularity.gd").new()
		well.set_meta("effect","black_hole")
		p.get_parent().add_child(well)
		well.global_position = p.global_position+(p.aim_point()+Vector2(0,100+p.height)-p.global_position).limit_length(660)
		p.sfx.cast("singularity")
	if is_instance_valid(twin) and "digital_twin" in Run.gold:
		_copy(twin.global_position-p.sprite.position,dir,dmg*.4,"digital_twin")
	for echo in echoes:
		if not echo.ally and "gold_afterimage" in Run.gold:
			_copy(echo.image.global_position-p.sprite.position,dir,dmg,"gold_afterimage")


func dealt(foe: Node, damage: float, hp: float) -> void:
	if p.dead or damage <= 0:
		return
	if "vampire_lord" in Run.gold:
		var amount := minf(damage,hp)*.05 if p._healing_rate()>0 else 0.
		var excess := maxf(0.,amount-(p.max_health-p.health))
		p.heal(amount)
		if excess > 0:
			p.add_overshield(excess,6.)
	if "overkill" in Run.gold and damage > hp:
		_transfer.call_deferred(foe.global_position,damage-hp)


func _transfer(at: Vector2, amount: float) -> void:
	if not is_inside_tree() or p.dead:
		return
	var best
	var distance := INF
	for foe in get_tree().get_nodes_in_group("npc"):
		var d := at.distance_squared_to(foe.global_position)
		if p.passives._hostile(foe) and d < distance:
			distance = d
			best = foe
	if best:
		best.hit(amount,best.global_position-Vector2(0,100+best.height),Vector2.ZERO,{"player":true,"kind":"overkill"})


func killed(foe: Node) -> void:
	if "gold_chain" in Run.gold:
		Blast.blast(p.get_parent(),foe.global_position,250,foe.max_health*.3,GOLD,{"player":true,"kind":"gold_chain","exclude":foe})
	if "parasite" in Run.gold and foe.get("boss_id") == null and randf() < .15:
		_ghost(foe.sprite,foe.global_position-Vector2(0,100+foe.height),15.,true)


func rewind() -> bool:
	if "time_debt" not in Run.gold or debt > 0 or p._history.is_empty():
		return false
	debt = 90.
	p.rewind(5.)
	p.invulnerable = 1.
	p._say("TIME DEBT","blue")
	return true


func _strike() -> void:
	var group := []
	for foe in get_tree().get_nodes_in_group("npc"):
		if p.passives._hostile(foe) and p.global_position.distance_to(foe.global_position) < 1900:
			group.append(foe)
	if group.is_empty():
		return
	var best := 0
	for foe in group:
		var count := 0
		for other in group:
			if foe.global_position.distance_squared_to(other.global_position) < 290*290:
				count += 1
		if count > best:
			best = count
			target = foe.global_position
	beam = .55
	satellite = 12.
	Blast.blast(p.get_parent(),target,290,175.,GOLD,{"player":true,"kind":"satellite"})
	p.sfx.cast("spectral_pulse")


func tick(delta: float) -> void:
	debt = maxf(0,debt-delta)
	clock += delta
	if "digital_twin" in Run.gold:
		if not is_instance_valid(twin):
			twin = _ghost(p.sprite,p.sprite.global_position,0)
		twin.texture = p.sprite.sprite_frames.get_frame_texture(p.sprite.animation,p.sprite.frame)
		twin.flip_h = p.sprite.flip_h
		twin.global_position = p.sprite.global_position+Vector2(-108,-32+sin(clock*3)*9)
	elif is_instance_valid(twin):
		twin.queue_free()
		twin = null
	for echo in echoes.duplicate():
		echo.life -= delta
		var image: Sprite2D = echo.image
		if echo.life <= 0 or ("parasite" if echo.ally else "gold_afterimage") not in Run.gold:
			echoes.erase(echo)
			image.queue_free()
			continue
		image.modulate.a = .64*minf(1,echo.life*2.)
		if echo.ally:
			image.global_position = image.global_position.move_toward(p.global_position+Vector2(140,-100-p.height),delta*335*Run.Pace.MOVEMENT)
			echo.cd -= delta
			if echo.cd <= 0:
				echo.cd = .75
				var origin: Vector2 = image.global_position+Vector2(0,100+p.height)
				var foe = p.trio.nearest(origin,Vector2.ZERO,1200)
				if foe:
					_bolt(origin,origin.direction_to(foe.global_position),22,foe)
	if "satellite" in Run.gold:
		satellite -= delta
		if satellite <= 0:
			satellite = .4
			_strike()
	if beam > 0:
		beam -= delta
		queue_redraw()
	light_tick -= delta
	if "neon_god" in Run.gold and p.in_light:
		illuminate()


func illuminate():
	if light_tick <= 0:
		light_tick = 2.
		for hue in ["red","orange","blue","green","purple"]:
			p._inverted_light(hue,2.1)


func _draw() -> void:
	if beam > 0:
		var end := to_local(target)
		draw_line(end-Vector2(0,1700),end,Color(GOLD,beam),95*beam)
		draw_line(end-Vector2(0,1700),end,Color.WHITE,22*beam)
		draw_arc(end,290,0,TAU,48,GOLD,4)
