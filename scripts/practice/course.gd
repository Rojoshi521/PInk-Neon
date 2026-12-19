extends Node2D
## Course checkpoints count completed city traversal actions. Reset returns
## to the course start, and the timer waits for the first movement.
var director
var rider
var legs := []
var index := 0
var tier := 0
var elapsed := 0.
var samples := []
var best := []
var frame := 0
var echo: AnimatedSprite2D
var start: Vector2
var running := false

func build(d, difficulty: int):
	director = d
	tier = difficulty
	rider = d._player()
	z_as_relative = false
	z_index = 9
	var routes = d.routes
	var walls := []
	for route in routes.arena_links:
		if route.kind=="Wall run" and routes.clear(route.a) and routes.clear(route.b):
			walls.append(route)
	routes.arena_links.clear()
	var last = routes.stop(d.ARENA_ORIGIN+d.CellBuilder.tile_pos(1,7))
	if walls:
		legs.append(walls[0])
		last = walls[0].b
	var nodes := [["Grind",4,6],["Zip line",7,5],["Jump pad",6,2],["Drop",4,2],
		["Grind",1,2],["Zip line",1,6],["Jump pad",4,4],["Grind",7,7],["Zip line",7,1]]
	for i in [4,6,9][tier]:
		var row: Array = nodes[i]
		# Break up the rail chain with a run across the plaza, then a
		# shortcut over the central barrier and a final sprint.
		if i in [4,6,8]:
			var transfer: Vector2i = {4:Vector2i(4,5),6:Vector2i(2,3),8:Vector2i(4,7)}[i]
			var entry = routes.stop(d.ARENA_ORIGIN+d.CellBuilder.tile_pos(transfer.x,transfer.y))
			if routes.clear(entry): last = entry
		var pos: Vector2 = d.ARENA_ORIGIN+d.CellBuilder.tile_pos(row[1],row[2])
		var deck = d.arena.get_node_or_null("Elevation1") if i==2 else null
		var goal = routes.stop(pos,deck)
		if not routes.clear(goal):
			for shift in [Vector2i.UP,Vector2i.LEFT,Vector2i.DOWN,Vector2i.RIGHT]:
				var check = routes.stop(pos+d.CellBuilder.tile_pos(shift.x,shift.y))
				if routes.clear(check):
					goal = check
					break
		routes.link(row[0],last,goal,false)
		legs.append(routes.links.pop_back())
		last = goal
	routes.arena_links.append_array(legs)
	start = legs[0].a.pos
	d._relocate(start)
	rider.flow.completed.connect(_completed)
	best = Run.training.ghosts.get(tier,[]) if d.options.ghost else []
	if best:
		echo = AnimatedSprite2D.new()
		echo.sprite_frames = rider.sprite.sprite_frames
		echo.scale = rider.sprite.scale
		echo.offset = rider.sprite.offset
		echo.modulate = Color(.35,1.,1.,.4)
		echo.play("walk_e" if echo.sprite_frames.has_animation("walk_e") else rider.sprite.animation)
		add_child(echo)

func _completed(kind: String,_accepted: bool):
	if index>=legs.size() or legs[index].kind!=kind: return
	if director.routes.dist(rider.global_position,legs[index].b.pos)>115.: return
	index += 1
	if index==legs.size():
		var lab = Run.training
		var pb: bool = elapsed<lab.records.get(tier,INF) and not lab.assisted()
		if pb:
			lab.records[tier] = elapsed
			lab.ghosts[tier] = samples.duplicate()
			lab.save()
		if lab.cfg.trial==4: return
		director.host.finish(("Personal best" if pb else "Finish")+"   %.2f s"%elapsed,lab.cfg.trial!=2 or elapsed<45.)

func _physics_process(dt: float):
	if not director or not director.started: return
	if rider._vaulting or rider.global_position.distance_to(start)>3.: running = true
	if running and index<legs.size():
		elapsed += dt
		if samples.size()<5000 and (not samples or elapsed-samples.back()[0]>.06):
			samples.append([elapsed,rider.sprite.global_position])
	if echo:
		while frame+1<best.size() and best[frame+1][0]<=elapsed: frame += 1
		echo.global_position = best[frame][1]
		if frame+1<best.size():
			var a: Array = best[frame]
			var b: Array = best[frame+1]
			echo.global_position = a[1].lerp(b[1],clampf((elapsed-a[0])/(b[0]-a[0]),0.,1.))
		echo.visible = elapsed<best.back()[0]
	queue_redraw()

func hint() -> String:
	if index>=legs.size(): return "FINISH"
	if not rider._vaulting and not director.routes.close_to(rider,legs[index].a):
		return "RUN TO CYAN    /    CTRL VAULT    /    %.2f s"%elapsed
	return "%02d / %02d    [V] %s    %.2f s" % [index+1,legs.size(),legs[index].kind.to_upper(),elapsed]

func _draw():
	if index>=legs.size(): return
	var r: Dictionary = legs[index]
	var a: Vector2 = director.routes.point(r.a)
	var b: Vector2 = director.routes.point(r.b)
	var tint := Color("5df6f5")
	if not rider._vaulting and not director.routes.close_to(rider,r.a):
		var origin: Vector2 = rider.global_position-Vector2(0,rider.height)
		draw_dashed_line(origin,a,Color("ffe570"),5.,19.)
		draw_circle(a,16.,Color("ffe570"))
	draw_dashed_line(a,b,Color(tint,.46),4.,23.)
	for p in [a,b]:
		draw_set_transform(p,0,Vector2(1,.5))
		draw_arc(Vector2.ZERO,83.+sin(elapsed*6.)*9.,0,TAU,40,tint if p==a else Color("ff438a"),6.)
	draw_set_transform(Vector2.ZERO,0)
	var dir := a.direction_to(b)
	var point := a.lerp(b,.55)
	for s in [-1,1]: draw_line(point,point-dir.rotated(.55*s)*37,tint,7.)
