extends "res://scripts/run/encore_fight.gd"
const LAND := [Vector2i(2,3),Vector2i(6,3),Vector2i(1,4),Vector2i(7,4),Vector2i(2,6),Vector2i(6,6)]
var vend_timer := 5.
var six_used := false
var bag := []
var spent := 0
var force_tip := false
var prone_time := 0.
var recovering := false
var upright := []
var single_tile := NONE
var momentum := Vector2.ZERO
var rng := RandomNumberGenerator.new()

func _init():
	special = "surge"

func _passive(dt: float) -> void:
	var offset: Vector2 = hero.global_position-boss.global_position
	boss.rig.modulate.a = .47 if absf(offset.x)<132 and offset.y<0 and offset.y>-410 and not recovering else 1.
	if recovering:
		prone_time -= dt
		boss.rig.prone = smoothstep(0.,.6,prone_time)
		if prone_time<.3: _restore()
		if prone_time<=0:
			recovering = false
			boss.rig.payload = 0
			boss.rig.play_action("idle",boss.facing)
		return
	if low and not six_used and active=="":
		boss.cooldown = 0.
		return
	if active in ["six_pack","tip"]: return
	vend_timer -= dt
	if vend_timer<=0:
		vend_timer = 8.
		if summons.size()<3:
			if bag.is_empty():
				bag = range(6)
				rng.seed = int(boss.max_health)+boss.sequence*103
				for i in range(5,0,-1):
					var j := rng.randi_range(0,i)
					var tmp = bag[i]
					bag[i] = bag[j]
					bag[j] = tmp
			var k: int = bag.pop_back()
			single_tile = LAND[k]
			boss.rig.vending = 1.
			boss.rig.tint = boss.rig.FLAVORS[k]
			summon(k,single_tile,1.3)
			EnemyAudio.play(boss,"prism_volley",EnemyAudio.Lane.BOSS)

func _approach(dt: float) -> void:
	# Melt the ice to make him wade, or refreeze the pool to lock his heading.
	if boss.terrain_kind=="water":
		boss._move_to(hero.global_position,boss.chase_speed*.45,dt,hero.on_piece)
		boss.rig.action = "walk"
	elif boss.terrain_kind=="ice" and momentum.length()>50.:
		boss.velocity = momentum
		boss._keep_off_ledges(dt)
		boss.move_and_slide()
		boss._update_height()
	else:
		super._approach(dt)
	momentum = boss.velocity


func _next_move() -> String:
	if low and not six_used: return "six_pack"
	if force_tip:
		force_tip = false
		boss.sequence = 0
		return "tip"
	return super._next_move()

func _start() -> void:
	momentum = Vector2.ZERO
	match active:
		"six_pack":
			six_used = true
			for n in summons: n.queue_free()
			summons.clear()
			boss.rig.vending = 1.
			for i in 6:
				summon(i,LAND[i],1.5+[1.2,1.8,0.,2.4,0.,3.][i])
		"surge":
			mask(func(x,y): return x in [2,6] and y>0)
		"tip":
			zones.clear()
			var landing := origin+direction*4
			if landing.clamp(Vector2i.ZERO,Vector2i(8,8))!=landing:
				direction = -direction
			var side := Vector2i(direction.y,-direction.x)
			if (origin+side).clamp(Vector2i.ZERO,Vector2i(8,8))!=origin+side: side = -side
			for i in range(1,5):
				marked.append(origin+direction*i)
				marked.append(origin+direction*i+side)
			boss.rig.reach = world(origin+direction*4)-boss.global_position
			message = "TIP OVER • MOVE SIDEWAYS"
		"syrup":
			marked.append(target)
			marked.append(Vector2i(7 if target.x<4 else 1,6 if target.y<4 else 2))
		_:
			var path := Vector2(target-origin).normalized()
			if path==Vector2.ZERO: path = Vector2.DOWN
			for x in 9:
				for y in 9:
					var delta := Vector2(Vector2i(x,y)-origin)
					if delta.dot(path)<0: continue
					var gap := absf(delta.cross(path))
					if gap<=.56 or (active=="coins" and absf(gap-delta.dot(path)*.58)<.5):
						marked.append(Vector2i(x,y))

func _lay_down() -> void:
	var reach: Vector2 = boss.rig.reach
	for path in ["Hitbox/Shape","FeetHitbox/Shape"]:
		var sensor = boss.get_node(path)
		upright.append([sensor,sensor.position,sensor.shape.size])
		sensor.rotation = reach.angle()-PI*.5
		sensor.position = reach*.5-Vector2(0,35)
		sensor.shape.size = Vector2(182,reach.length()+70)
	boss.nameplate.position = reach*.5-Vector2(0,144)

func _restore() -> void:
	for state in upright:
		state[0].rotation = 0.
		state[0].position = state[1]
		state[0].shape.size = state[2]
	upright.clear()
	boss.nameplate.position = Vector2(0,-boss.nameplate_height)

func _cast_tick(_dt: float) -> void:
	if active=="tip": boss.rig.prone = 1.-smoothstep(0.,.38,remaining)

func _impact() -> void:
	if active=="six_pack":
		vend_timer = 8.
		finish()
		return
	strike(-1.,240 if active=="jet" else 0.)
	if active=="syrup":
		for t in marked:
			if t not in FloorArt.DRAINS: zone(t,"syrup",3.)
	if active=="tip":
		spent = 0
		recovering = true
		prone_time = 2.4
		boss.rig.prone = 1.
		_lay_down()
		var reach: Vector2 = boss.rig.reach
		expose(1.8,1.35,"prone")
		boss.rig.reach = reach
		boss.cooldown = 2.4
		boss.rig.duration = 2.4
		return
	if active=="surge": force_tip = true
	spent = 5 if force_tip else mini(5,spent+1)
	boss.rig.payload = spent
	finish(.25 if low and spent>=4 else -1.)

func _effects(f: float) -> void:
	if active=="six_pack":
		for i in 6:
			var p := FloorArt.pos(LAND[i])
			draw_arc(p,55,0,TAU,24,boss.rig.FLAVORS[i],7)
			caption(p+Vector2(0,30),boss.rig.SYMBOLS[i],Color.WHITE)
	elif active in ["cannon","coins","syrup","jet"]:
		for t in (marked if active=="syrup" else [target]):
			var p := to_local(boss.global_position).lerp(FloorArt.pos(t),f)-Vector2(0,180*(1-f)+101*sin(f*PI))
			draw_circle(p,24,INK)
			draw_circle(p,19,FloorArt.GOLD if active=="coins" else FloorArt.CYAN)
			draw_line(p-Vector2(16,0),p+Vector2(16,0),Color.WHITE,4)
