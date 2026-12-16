extends Node2D
## Mounted directly on an exposed CityBorder, after its buildings and sill.
## Contact points are on the perimeter. The two safe floor stops are inset.
const Grid = preload("res://scripts/map/cell_grid.gd")
const PANEL = preload("res://art/terrain/wall_panel.svg")
const SIGN = preload("res://art/terrain/wall_run_sign.svg")
const HEIGHT := 128.
const GOLD := Color("ffae42")
const INK := Color("150e20")
var routes
var a: Dictionary
var b: Dictionary
var span: float
var clock := 0.
var heading := 0.
var runner := -1.


func install(owner_routes, face, lift: float, list: Array) -> bool:
	routes = owner_routes
	a = _landing(face,lift,false)
	b = _landing(face,lift,true)
	if not a or not b: return false
	span = b.offset-a.offset
	if span<Grid.W*2.: return false
	# The local vertical axis remains upright on both isometric slopes.
	transform = Transform2D(face.axis,Vector2.DOWN,face.axis*a.offset+Vector2.UP*HEIGHT)
	material = routes.material
	face.add_child(self)
	a.wall = self
	b.wall = self
	var link := {"kind":"Wall run","a":a,"b":b,"both":true}
	list.append(link)
	# Joining another block removes this face, including its route and art.
	tree_exiting.connect(func(): list.erase(link),CONNECT_ONE_SHOT)
	return true


func _landing(face, lift: float, far_end: bool) -> Dictionary:
	for inset in [1.,1.5,2.,2.5]:
		var offset: float = (face.slots-inset if far_end else inset)*Grid.W
		var contact: Vector2 = face.global_position+face.axis*offset+Vector2.DOWN*lift
		for gap in [82.,125.,158.]:
			var pos: Vector2 = contact+Vector2.DOWN*gap
			var level: Array = routes.CB.WalkableScript.level_height(routes.get_tree(),pos)
			if not is_equal_approx(level[0],lift): continue
			if level[1] and not level[1].district: continue
			var stop: Dictionary = routes.stop(pos,level[1])
			if not routes.clear(stop) or routes.director.terrain.at(pos,lift): continue
			stop.contact = contact
			stop.offset = offset
			return stop
	return {}


func blocked_by(box: Rect2) -> bool:
	if not box.has_area(): return false
	# Clip the wall to the horizontal extent of a foreground object. Include
	# the runner's silhouette above the foot line and the grips below it.
	var from := global_position
	var to := to_global(Vector2(span,0))
	box = box.grow_individual(35.,50.,35.,154.)
	if box.end.x<minf(from.x,to.x) or box.position.x>maxf(from.x,to.x): return false
	var lo := clampf(inverse_lerp(from.x,to.x,box.position.x),0.,1.)
	var hi := clampf(inverse_lerp(from.x,to.x,box.end.x),0.,1.)
	var y0 := lerpf(from.y,to.y,lo)
	var y1 := lerpf(from.y,to.y,hi)
	return minf(y0,y1)<=box.end.y and maxf(y0,y1)>=box.position.y


func _process(delta: float):
	if not is_visible_in_tree(): return
	var view := get_canvas_transform().affine_inverse()*get_viewport_rect().grow(260.)
	if not view.intersects(Rect2(global_position,Vector2.ONE).expand(to_global(Vector2(span,0)))): return
	clock += delta
	var focus: Dictionary = routes.journey if routes.journey else (routes.choices[routes.selected] if routes.choices else {})
	heading = 0.
	runner = -1.
	if focus and focus.a.get("wall")==self:
		heading = 1. if focus.a.offset==a.offset else -1.
		if routes.journey:
			var p = routes.director._player()
			if p and p.wall_direction!=Vector2.ZERO:
				runner = to_local(p.global_position-Vector2.DOWN*(p.height+p._vault_lift)).x
	queue_redraw()


func _draw():
	var count := maxi(1,roundi(span/150.))
	var pitch := span/count
	draw_rect(Rect2(-49,-51,span+98.,102),INK)
	for i in count:
		var x := i*pitch
		draw_texture_rect(PANEL,Rect2(x,-43,pitch+1.,86),false)
		var mid := x+pitch*.5
		var dir := heading if heading!=0. else (1. if mid<span*.5 else -1.)
		var lit := .5+.5*sin(clock*7.-mid*dir*.022)
		if runner>=0.:
			lit = clampf(1.-absf(mid-runner)/180.,0.,1.)
		var tone := GOLD.lerp(Color.WHITE,lit*.85)
		for j in 2:
			var tip := Vector2(mid+dir*((j-.5)*26.+8.+sin(clock*5.)*5.),0)
			draw_polyline([tip+Vector2(-dir*17,-16),tip,tip+Vector2(-dir*17,16)],tone,8,true)
		draw_rect(Rect2(x+8,40,pitch-16.,6),Color(tone,.4+.6*lit))
	for end in [0.,span]:
		draw_rect(Rect2(end-29,-49,58,97),INK)
		for i in 3:
			var pulse := .5+.5*sin(clock*7.+i*1.7)
			draw_rect(Rect2(end-20,-36+i*27,40,17),GOLD.lerp(Color.WHITE,pulse))
		# Vertical illuminated grips lead up the facade, never onto the road.
		for i in 3:
			draw_rect(Rect2(end-13,58+i*21,26,10),Color(GOLD,.45+.55*sin(clock*4.+i)*.5))
	# Put a readable sign at each entrance without mirroring the text.
	var mirror := -1. if transform.x.x<0 else 1.
	for x in ([80.,span-80.] if span>510. else [span*.5]):
		draw_set_transform(Vector2(x,-78),0,Vector2(mirror,1))
		draw_texture_rect(SIGN,Rect2(-109,-30,218,60),false)
	draw_set_transform(Vector2.ZERO)
	if runner<0.: return
	for i in 10:
		var t := fposmod(clock*4.+i*.37,1.)
		var spark := Vector2(runner-heading*(12.+t*143.),sin(i*3.9)*t*51.+t*t*50.)
		draw_line(spark,spark-Vector2(heading*18.,0),Color(GOLD,1.-t),4,true)
