extends "res://scripts/run/encore_fight.gd"
var initial_hp := 0.
var hold := 0.
var valve := NONE
var delayed := false
var bubbles := []
var splash_target := NONE
var level := 0.

func _init():
	special = "regen"

func _approach(_dt: float) -> void:
	boss._face(hero.global_position-boss.global_position)

func _passive(dt: float) -> void:
	# The head surfaces to meet the rider. There is still only one damage receiver.
	level = move_toward(level,54. if hero.height>27 else 0.,dt*164.)
	boss.height = level
	boss.nameplate.position.y = -boss.nameplate_height-level
	boss.get_node("Hitbox").position.y = -level
	boss.z_index = 1 if level>27 else 0
	if active=="regen": return
	var near := tile(hero)
	var bay := Vector2i(clampi(near.x,3,5),clampi(near.y,3,5))
	if active=="breach": bay = target
	boss.global_position = boss.global_position.move_toward(world(bay),dt*boss.chase_speed)

func _next_move() -> String:
	var move := super._next_move()
	if move=="tail" and hero.height<27: return "undertow"
	return move

func _start() -> void:
	upper = hero.height>27
	z_index = 2 if upper or active=="regen" or zones.any(func(z): return z.upper) else -5
	match active:
		"acid":
			splash_target = target
			marked.append(target)
		"tail":
			marked.append(target)
			for s in [-1,1]:
				var t := target+(Vector2i(0,s) if target.x in [2,6] else Vector2i(s,0))
				if FloorArt.deck(t): marked.append(t)
		"mine":
			bubbles.clear()
			for t in [target,Vector2i(4,5 if target.y<=4 else 3)]:
				marked.append(t)
				var mine = summon(-1,t,0.)
				mine.height = 54 if upper else 0
				mine.z_index = 1 if upper else 0
				mine.get_node("Hitbox").position.y = -mine.height
				bubbles.append(mine)
		"breach":
			target = Vector2i(clampi(target.x,2,6),3 if target.y<=4 else 5)
			marked.append(target)
		"undertow":
			upper = false
			mask(func(x,y): return absi(x-4)<=1 and absi(y-4)<=1)
		"regen":
			initial_hp = boss.health
			hold = 0.
			valve = NONE
			zones.clear()
			message = "HOLD A VALVE OR BREAK THE GILLS"

func _cast_tick(dt: float) -> void:
	if active=="regen":
		boss.global_position = boss.global_position.move_toward(world(Vector2i(4,4)),dt*210)
		var current := tile(hero)
		if current!=valve: hold = 0.
		valve = current
		if valve in FloorArt.VALVES and hero.height>27: hold += dt
		if hold>=.4 or initial_hp-boss.health>=boss.max_health*.05:
			zones.clear()
			expose(1.8,1.3)
	elif active=="undertow" and remaining<=.6 and hero.height<27 and not boss._protected_target():
		hero.velocity += hero.global_position.direction_to(world(Vector2i(4,4)))*dt*1650
	elif active=="mine":
		for i in bubbles.size():
			if not is_instance_valid(bubbles[i]) or bubbles[i].dead:
				marked.erase(target if i==0 else Vector2i(4,5 if target.y<=4 else 3))

func _impact() -> void:
	if active=="regen":
		boss.health = minf(boss.max_health,boss.health+boss.max_health*.06)
		boss.nameplate.health = boss.health
	elif active=="mine":
		strike()
		for n in bubbles:
			if is_instance_valid(n): n.queue_free()
		bubbles.clear()
	else:
		strike()
		if active=="acid":
			_pool(target)
			if low and beat==0:
				beat = 1
				arm(1.4)
				target = Vector2i(4,5 if splash_target.y<=4 else 3)
				upper = true
				z_index = 2
				marked.append(target)
				return
	finish()

func _pool(t: Vector2i) -> void:
	if upper and (not FloorArt.deck(t) or t in FloorArt.VALVES): return
	for z in zones.duplicate():
		if z.tile==t: zones.erase(z)
	if zones.size()>=3: zones.pop_front()
	if upper:
		# Reject split decks. Every dry cell must still reach a valve and ramp.
		var wet := [t]
		for z in zones:
			if z.upper: wet.append(z.tile)
		var seen := [FloorArt.VALVES[0]]
		var index := 0
		while index<seen.size():
			for step in [Vector2i.UP,Vector2i.DOWN,Vector2i.LEFT,Vector2i.RIGHT]:
				var q: Vector2i = seen[index]+step
				if FloorArt.deck(q) and q not in seen and q not in wet: seen.append(q)
			index += 1
		if seen.size()+wet.size()!=26: return
	hazard_cd = .75
	zone(t,"acid",4.,upper)

func _effects(f: float) -> void:
	if active=="regen":
		for t in FloorArt.VALVES:
			paint_tile(t,MINT,true,hold/.4 if valve==t else 0.)
			caption(FloorArt.pos(t)-Vector2(0,57),"FLUSH",MINT)
	if active=="acid":
		var p := to_local(boss.global_position)-Vector2(0,105+boss.height)
		var dst := FloorArt.pos(target)-Vector2(0,54 if upper else 0)
		var glob := p.lerp(dst,f)-Vector2(0,175*sin(f*PI))
		draw_circle(glob,31,INK)
		draw_circle(glob,25,FloorArt.LIME)
		draw_circle(glob-Vector2(7,7),8,Color.WHITE)
