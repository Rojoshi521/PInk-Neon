extends Node2D
## Polygons live in tile coordinates. The combat query uses the unlifted
## transform and the drawing uses the same polygons projected onto the deck.
const Grid = preload("res://scripts/map/cell_grid.gd")
const Graphics = preload("res://scripts/graphics.gd")
const FIXED := ["Sunburst","Tollgate","Eclipse","Crossroads","Light Fins","Horizon","Corner Pocket","Glasshouse","Skyrail","Underpass"]
var fill: Node2D
var rim: Node2D
var _detail := -1
var kind: String
var ground: Transform2D
var screen: Transform2D
var lift := 0.0
var slope := 0.0
var half := Vector2.ONE
var route_start := 0.0
var route_length := 1.0
var zones: Array[PackedVector2Array] = []
var samples := PackedVector2Array()
var tint: Color:
	set(value):
		if tint == value: return
		tint = value
		if fill:
			fill.queue_redraw()
			rim.queue_redraw()
var time := 0.0
var bounds: Rect2


func setup(key: String, origin: Vector2, along: Vector2, across: Vector2, height: float, grade := 0.) -> void:
	kind = key
	if kind in FIXED:
		fill = Node2D.new()
		rim = Node2D.new()
		for layer in [fill,rim]:
			layer.show_behind_parent = true
			add_child(layer)
		fill.draw.connect(_fixed_fill)
		rim.draw.connect(_fixed_rim)
	ground = Transform2D(Grid.project(along.x,along.y),Grid.project(across.x,across.y),origin)
	lift = height
	slope = grade
	screen = ground
	screen.origin.y -= lift
	screen.x.y -= grade


func covers(point: Vector2, height: float) -> bool:
	if not bounds.has_point(point):
		return false
	var p := ground.affine_inverse()*point
	if absf(lift+slope*p.x-height)>26.:
		return false
	for zone in zones:
		if Geometry2D.is_point_in_polygon(p,zone):
			return true
	return false


func _add(poly: PackedVector2Array, sample: Vector2) -> void:
	zones.append(poly)
	samples.append(ground*sample)
	for p in poly:
		bounds = bounds.expand(ground*p)


func _box(x: float, y: float, w: float, h: float) -> void:
	_add(PackedVector2Array([Vector2(x,y),Vector2(x+w,y),Vector2(x+w,y+h),Vector2(x,y+h)]),Vector2(x+w*.5,y+h*.5))


func _oval(center: Vector2, radius: Vector2, angle := 0.) -> void:
	var poly := PackedVector2Array()
	for k in 32:
		poly.append(center+(Vector2.from_angle(k*TAU/32.)*radius).rotated(angle))
	_add(poly,center)


func _fan(angle: float, radius: float, arc: float) -> void:
	var poly := PackedVector2Array([Vector2.ZERO])
	for k in 33:
		poly.append(Vector2.from_angle(angle+arc*(k/16.-1.))*radius)
	_add(poly,Vector2.from_angle(angle)*radius*.6)


func update_pattern(t: float, paint := true) -> void:
	time = t
	if paint:
		queue_redraw()
		if fill:
			fill.self_modulate.a = .29+.07*sin(time*3.4)
			if _detail != Graphics.lighting:
				_detail = Graphics.lighting
				rim.queue_redraw()
	if zones and fill:
		return
	zones.clear()
	samples.clear()
	bounds = Rect2(ground.origin,Vector2.ZERO)
	match kind:
		"Sunburst":
			_oval(Vector2.ZERO,Vector2.ONE*2.)
		"Night Watch":
			_fan(-PI/4.+.57*sin(t*.83),3.95,.53)
		"Sakura":
			for k in 5:
				var a := k*TAU/5.+.36
				var d := 1.12+.16*sin(t*1.6)
				_oval(Vector2.from_angle(a)*d,Vector2(d,.64),a)
		"Tollgate":
			_box(-2.67,-.92,5.34,1.84)
		"Eclipse":
			for k in 4:
				var ring := PackedVector2Array()
				for j in 34:
					var a := (k+(j if j<17 else 33-j)/16.)*PI*.5
					ring.append(Vector2.from_angle(a)*(2.18 if j<17 else 1.22))
				_add(ring,Vector2.from_angle((k+.5)*PI*.5)*1.7)
		"Crossroads":
			_box(-2.74,-.53,5.48,1.06)
			for y in [-2.74,.53]:
				_box(-.53,y,1.06,2.21)
		"Fireflies":
			for k in 3:
				_oval(Vector2.from_angle(k*TAU/3.+t*.57+.6)*1.57,Vector2.ONE*.99)
		"Switchback":
			for k in 2:
				_fan(t*.51-.34+PI*k,2.8,.69)
		"Dance Floor":
			for i in range(-2,2):
				for j in range(-2,2):
					if (i+j+floori(t/2.))%2==0:
						_box(i+.025,j+.025,.95,.95)
		"High Tide":
			var wave := PackedVector2Array()
			for j in 50:
				var u := (j if j<25 else 49-j)*.25-3.
				wave.append(Vector2(u,2.38+1.03*sin(t*1.4)+.63*sin(u*1.28+t*.8)+(-.8 if j<25 else .8)))
			_add(wave,(wave[12]+wave[37])*.5)
		"Light Fins":
			for k in 4:
				_box(0,-2.291+1.3*k,4.6,.682)
		"Horizon":
			_add(PackedVector2Array([Vector2(-1.65,0),Vector2(1.65,0),Vector2(2.73,2.94),Vector2(-2.73,2.94)]),Vector2(0,1.47))
		"Equalizer":
			for k in 6:
				_box(0,-2.39+.8*k,2.64+1.64*sin(k*TAU/6.-t*2.1),.78)
		"Corner Pocket":
			_box(0,0,5,1.35)
			_box(0,1.35,1.35,3.65)
		"Step Sequence":
			var start: int = [0,1,2,1][floori(t*1.65)%4]
			for k in range(start,start+3):
				_box(-half.x+k*.4*half.x,-half.y,.4*half.x,half.y*2.)
		"Turntable":
			_fan(t*.75+PI,minf(half.x,half.y),PI-.7)
		"Relay Bridge":
			# Clip the travelling panels at the joints, keeping phase across ramps.
			for k in range(-1,2):
				var a := (fmod(t*1.1,3.)+3*k)*route_length/6.-route_start
				var b := minf(half.x*2.,a+.28*route_length)
				a = maxf(0.,a)
				if b-a>.001:
					_box(a-half.x,-half.y,b-a,2.*half.y)
		_:
			_box(-half.x,-half.y,2.*half.x,2.*half.y)
	bounds = bounds.grow(1.)


func _edge(a: Vector2, b: Vector2, alpha := .9) -> void:
	draw_line(screen*a,screen*b,Color(tint,alpha*.23),13.,true)
	draw_line(screen*a,screen*b,Color(tint.lightened(.35),alpha),3.2,true)


# Fixed fields pulse by changing alpha. Their shape and outlines only
# need tessellation when first drawn or when the lamp changes color.
func _fixed_fill():
	for zone in zones:
		fill.draw_colored_polygon(screen*zone,tint)


func _fixed_rim():
	for zone in zones:
		_outline(rim,screen*zone)


func _outline(canvas: Node2D, poly: PackedVector2Array):
	poly.append(poly[0])
	if Graphics.lighting == 2:
		canvas.draw_polyline(poly,Color(tint,.14),14.,true)
	canvas.draw_polyline(poly,Color(tint.lightened(.23),.77),3.,Graphics.lighting>0)


func _draw() -> void:
	if tint.a <= 0.:
		return
	if not fill:
		var alpha := .29+.07*sin(time*3.4)
		for zone in zones:
			var poly := screen*zone
			draw_colored_polygon(poly,Color(tint,alpha))
			_outline(self,poly)
	# Preserve alternating-floor telegraphs at every detail level.
	if Graphics.lighting == 0 and kind != "Dance Floor":
		return
	match kind:
		"Sunburst","Eclipse":
			var r := lerpf(1.22 if kind=="Eclipse" else .12,2. if kind=="Sunburst" else 2.18,fmod(time*.65,1.))
			var ring := PackedVector2Array()
			for i in 49:
				ring.append(screen*(Vector2.from_angle(i*TAU/48.)*r))
			draw_polyline(ring,Color(tint,.7),4.,true)
		"Dance Floor":
			if fmod(time,2.)>1.55:
				for p in samples:
					var at := ground.affine_inverse()*p
					at.y += 1. if floori(at.y)%2==0 else -1.
					var corners := PackedVector2Array()
					for v in [Vector2(-1,-1),Vector2(1,-1),Vector2(1,1),Vector2(-1,1),Vector2(-1,-1)]:
						corners.append(screen*(at+v*.39))
					draw_polyline(corners,Color(tint,.55),3.,true)
		"Tollgate","Crossroads","Light Fins","Horizon","Corner Pocket":
			for zone in zones:
				var k := fmod(time*.53,1.)
				var i := 1 if zone[0].distance_to(zone[1])<zone[1].distance_to(zone[2]) else 0
				_edge(zone[i].lerp(zone[i+1],k),zone[(i+3)%4].lerp(zone[i+2],k),.6)
		"Glasshouse":
			if Graphics.lighting < 2: return
			for i in 6:
				for j in 6:
					var c := (Vector2(i,j)-Vector2.ONE*2.5)*half/3.
					var strength := .5+.5*cos(c.length()*5.-time*4.)
					var panel := PackedVector2Array()
					for v in [Vector2(-1,-1),Vector2(1,-1),Vector2(1,1),Vector2(-1,1)]:
						panel.append(screen*(c+v*half*.15))
					draw_colored_polygon(panel,Color(tint.lightened(.27),strength*.55))
					panel.append(panel[0])
					draw_polyline(panel,Color(tint,.82),2.,true)
		"Step Sequence":
			for i in 6:
				var x := (i*.4-1.)*half.x
				_edge(Vector2(x,-half.y),Vector2(x,half.y),.5)
		"Turntable":
			for i in 32:
				var v := Vector2.from_angle(i*TAU/32.+time*.75)*minf(half.x,half.y)
				_edge(v*.9,v,.75 if i>3 and i<29 else .18)
		"Skyrail","Relay Bridge":
			for side in [-1.,1.]:
				var a := Vector2(-half.x,half.y*side*.94)
				var b := Vector2(half.x,a.y)
				_edge(a,b)
				if kind=="Skyrail":
					var f := fmod(time*.65,1.)
					_edge(a.lerp(b,f*.84),a.lerp(b,f*.84+.16))
				else:
					var cable := PackedVector2Array()
					for i in 13:
						var p := screen*a.lerp(b,i/12.)
						var q := p-Vector2.DOWN*(26.+64.*pow((i-6)/6.,2))
						cable.append(q)
						if i%3==0:
							draw_line(p,q,Color("232037"),8.)
							draw_line(p,q,tint,3.)
					draw_polyline(cable,Color("211d39"),10.,true)
					draw_polyline(cable,tint,4.,true)
		"Underpass":
			for i in 5:
				var x := (fmod(time*.5+i*.2,1.)*2.-1.)*half.x
				_edge(Vector2(x,-half.y),Vector2(x,half.y),.35)
