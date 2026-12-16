extends "res://scripts/run/encore_fight.gd"
var last := NONE
var fakes := []
var blocked := []
var visible_time := 0.
var hide_time := 0.
var rattle := false
var caught := false
var knocks := 0
var rng := RandomNumberGenerator.new()

func _init():
	special = "dive"

func _passive(dt: float) -> void:
	visible_time -= dt
	if rattle and hide_time>0:
		hide_time -= dt
		boss.rig.hidden_depth = minf(1.,boss.rig.hidden_depth+dt*7)
		if hide_time<=0:
			move_boss(last)
			boss.rig.hidden_depth = 1.
			boss.rig.visible = true
			boss.nameplate.visible = true
		else:
			boss.rig.visible = hide_time>.45
			boss.nameplate.visible = false

func _next_move() -> String:
	if visible_time>0 and boss._ultimate_ready(): return ""
	return super._next_move()

func _start() -> void:
	match active:
		"hop","dive": _route()
		"lid":
			mask(func(x,y): return x==target.x)
		"fan":
			mask(func(x,y):
				var v := Vector2i(x,y)-origin
				return v.x*direction.x+v.y*direction.y in [0,1,2] and absi(v.x*direction.y-v.y*direction.x)<=1)
		"magnet":
			mask(func(x,y): return x==origin.x or y==origin.y)
		"garbage":
			blocked.clear()
			var options := FloorArt.BINS.duplicate()
			options.sort_custom(func(a,b): return a.distance_squared_to(target)<b.distance_squared_to(target))
			for i in 2:
				marked.append(options[i])
				blocked.append(options[i])

func _route() -> void:
	caught = false
	rattle = true
	knocks = 0
	hide_time = .55
	var here := tile(hero)
	blocked.clear()
	for z in zones: blocked.append(z.tile)
	var options := FloorArt.BINS.filter(func(t): return t!=last and t!=here and t not in blocked)
	options.sort_custom(func(a,b): return a.distance_squared_to(here)<b.distance_squared_to(here))
	var pick := 0
	rng.seed = boss.sequence*132+beat*27+here.x
	if options[1].distance_to(here)<=2: pick = rng.randi_range(0,1)
	last = options.pop_at(pick)
	fakes = options.slice(0,2) if low or active=="dive" else []
	arm(.55+maxf(MOVES[active][0],last.distance_to(here)*1.1))
	message = "FIND THREE TAILS"

func receive_hit(amount: float) -> float:
	if rattle:
		if hide_time>0: return 0.
		if amount>0: caught = true
	return super.receive_hit(amount)

func _cast_tick(_dt: float) -> void:
	if not rattle or hide_time>0: return
	if caught:
		rattle = false
		boss.rig.hidden_depth = 0.
		visible_time = 2.4
		expose(2. if active=="dive" else 1.5,1.25)
		return
	if knocks<3 and warning-remaining>.55+.28*knocks:
		knocks += 1
		EnemyAudio.play(boss,"rampage_hit",EnemyAudio.Lane.BOSS,.05,1.4)

func _impact() -> void:
	if rattle:
		rattle = false
		boss.rig.hidden_depth = 0.
		target = tile(hero)
		if active=="hop":
			arm(1.2)
			marked.append(target)
		else:
			arm(1.15)
			mask(func(_x,y): return y==target.y)
		return
	if active=="garbage":
		for t in marked: zone(t,"garbage",2.5)
		blocked.clear()
	else: strike()
	if active=="hop":
		move_boss(target)
		visible_time = 2.4
	if active=="lid" and beat==0:
		beat = 1
		arm(.95)
		mask(func(x,_y): return x==target.x)
		return
	if active=="dive" and beat<2:
		beat += 1
		_route()
		return
	finish()

func _effects(f: float) -> void:
	if rattle and hide_time<=0:
		for t in [last]+fakes:
			var p := FloorArt.pos(t)
			draw_arc(p+Vector2(0,-42),62+5*sin(boss.rig.clock*30),PI,TAU,16,FloorArt.LIME,5)
			if t==last: paint_tile(t,MINT,false,f)
	elif active in ["lid","dive"] and not rattle:
		var step := Vector2(-154,77) if active=="lid" else Vector2(154,77)
		var p := FloorArt.pos(target)+step*((f if beat==0 else 1.-f)*8-(target.y if active=="lid" else target.x))
		draw_circle(p,42,INK)
		draw_circle(p,35,FloorArt.STEEL_GREY)
		draw_line(p,p+Vector2.RIGHT.rotated(f*TAU*2)*31,Color.WHITE,6)
	elif active=="magnet":
		for t in marked:
			draw_circle(FloorArt.pos(t).lerp(FloorArt.pos(origin),f),13,FloorArt.STEEL_GREY)
