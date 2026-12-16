extends Node2D
## Tile-space solids. The plinth, pick outline and walking collision use
## the same four corners. Rotation changes the visible faces and equipment.
const PREFIX := "kit:"
const GROUP := "Street kit"
const INK := Color("090f21")
const STEEL := Color("485979")
const TRIM := Color("859cc0")
const MINT := Color("53eee9")
const ROSE := Color("ff599f")
const GOLD := Color("ffb347")
# Name, width, depth, height, enamel, front treatment.
const PARTS := {
	"case":["Case", .75,.5,47, MINT,"cargo"],
	"cargo":["Freight", 1.5,.75,84, GOLD,"cargo"],
	"locker":["Lockers", 1,.5,138, ROSE,"cargo"],
	"vent":["Vent", .75,.75,42, MINT,"fan"],
	"cooler":["Chiller", 1.5,1,83, MINT,"fan"],
	"relay":["Relay", .5,.5,123, GOLD,"signal"],
	"power":["Substation", 1,1,145, ROSE,"signal"],
	"bench":["Bench", 1.5,.5,34, MINT,"seat"],
	"divider":["Divider", 2,.25,69, GOLD,"stripe"],
	"stop":["Road stop", 1,.5,49, ROSE,"stripe"],
	"stall":["Storefront", 1.5,1,163, ROSE,"shop"],
	"booth":["Booth", .75,.75,153, MINT,"shop"],
	"wall":["Panel wall", 2,.25,142, ROSE,"signal"],
	"rail":["Low wall", 2,.25,40, MINT,"signal"],
	"plinth":["Plinth", 1,1,30, GOLD,"seat"],
	"capacitor":["Pulse bank", 1,.5,116, MINT,"charge"],
	"transit":["Metro map", 1.25,.375,159, ROSE,"route"],
	"capsule":["Capsule dispenser", .75,.75,152, Color("b989ff"),"capsule"],
	"chill":["Coolant manifold", 1.25,.625,76, Color("54afff"),"pipe"],
	"solar":["Solar barricade", 1.25,.5,63, GOLD,"solar"],
	"bass":["Speaker stack", .625,.625,146, Color("ff5a63"),"bass"]
}

var base := PackedVector2Array()
var hull := PackedVector2Array()
var size_tiles: Vector2
var lift: float
var paint: Color
var style: String
var facing: int
var rotor_angle := 0.


static func footprint(key: String, turns: int) -> Vector2:
	var data: Array = PARTS[key.trim_prefix(PREFIX)]
	return Vector2(data[1],data[2]) if turns % 2 == 0 else Vector2(data[2],data[1])


func setup(key: String, turns: int) -> void:
	var data: Array = PARTS[key.trim_prefix(PREFIX)]
	size_tiles = footprint(key, turns)
	facing = (turns + 1) % 4
	lift = data[3]
	paint = data[4]
	style = data[5]
	base = _ring(0,0)
	hull = Geometry2D.convex_hull(base + _ring(lift,0))


func get_rect() -> Rect2:
	var result := Rect2()
	for p in hull:
		result = result.expand(p)
	return result


func contains_point(p: Vector2) -> bool:
	return Geometry2D.is_point_in_polygon(p,hull)


func _ring(z: float, inset: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for corner in [Vector2(-1,-1),Vector2(1,-1),Vector2(1,1),Vector2(-1,1)]:
		var p: Vector2 = corner * (size_tiles * .5 - Vector2.ONE * inset)
		pts.append(preload("res://scripts/map/cell_grid.gd").project(p.x,p.y) - Vector2(0,z))
	return pts


func _panel(poly: PackedVector2Array, color: Color, line := 2.0) -> void:
	draw_colored_polygon(poly,color)
	if line > 0:
		var border := poly.duplicate()
		border.append(poly[0])
		draw_polyline(border,INK,line,true)


func _band(a: Vector2, b: Vector2, z: float, height: float, color: Color, margin := .06) -> void:
	var start := a.lerp(b,margin) + Vector2.UP*z
	var end := b.lerp(a,margin) + Vector2.UP*z
	var rise := Vector2.UP * height
	_panel([start,end,end+rise,start+rise],color,0)


func _draw() -> void:
	var roof := _ring(lift,.012)
	for side in [1,2]:
		var a := base[side]
		var b := base[side+1]
		var front: bool = side == facing
		var wall := STEEL.darkened(.17 if side == 2 else .44)
		_panel([a,b,roof[side+1],roof[side]],wall,3)
		_band(a,b,0,8,INK,.0)
		_band(a,b,9,lift-17,wall.darkened(.5))
		var count := maxi(1,roundi(absf(b.x-a.x)/41))
		for i in count:
			var l := a.lerp(b,(i+.09)/count)
			var r := a.lerp(b,(i+.91)/count)
			_band(l,r,12,lift-24,wall,.0)
			if front and style == "shop":
				_band(l,r,51,lift-73,paint.darkened(.47),.0)
				_band(l,r,82,lift-104,paint,.0)
				_band(l,r,lift-30,7,Color("ffe4f1"),.0)
				_band(l,r,56,4,paint,.0)
				# The counter has a lit return and a row of stocked shelves.
				_band(l,r,60,7,INK,0)
				for k in 3:
					var left := l.lerp(r,(k+.12)/3)
					var right := l.lerp(r,(k+.86)/3)
					_band(left,right,67,8+(i+k)%3*4,TRIM if k == 0 else GOLD,0)
				_band(l,r,43,7,TRIM,0)
				_band(l,r,39,4,INK,0)
			elif style == "shop":
				for h in range(20,61,8):
					_band(l,r,h,4,INK,.16)
				_band(l,r,lift-45,16,INK,.1)
				_band(l,r,lift-41,7,paint,.17)
			elif style == "fan" or (style == "signal" and not front):
				for h in range(16,int(lift)-12,7):
					_band(l,r,h,3,INK)
			elif style == "stripe":
				var start := l.lerp(r,.14) + Vector2.UP*14
				var end := l.lerp(r,.76) + Vector2.UP*(lift-15)
				draw_line(start,end,paint if i%2 == 0 else TRIM,8,true)
			elif style == "cargo":
				draw_line(l+Vector2.UP*11,l+Vector2.UP*(lift-12),TRIM,3,true)
				_band(l,r,16,5,paint if front else INK,.25)
				if lift > 70:
					_band(l,r,lift-38,13,INK,.2)
					_band(l,r,lift-34,5,TRIM,.29)
					if lift > 100:
						for slot in 3:
							_band(l,r,32+slot*8,4,INK,.19)
			elif style == "signal":
				_band(l,r,14,lift-30,paint.darkened(.5),.24)
				_band(l,r,19,lift-40,paint,.39)
		if side==1+facing%2 or style in ["bass","capsule"]:
			_equipment(a,b)
		elif style in ["pipe","charge","solar","route"]:
			for slot in 3:
				_band(a,b,lift-20-slot*8,4,INK,.21)
			_band(a,b,12,4,paint,.28)
		_band(a,b,lift-10,8,INK,0)
		_band(a,b,lift-8,4,paint if front else TRIM,.03)
	_panel(roof,STEEL,3)
	_panel(_ring(lift,.045),Color("28334f"),1.5)
	var start := roof[facing]
	var end := roof[(facing+1)%4]
	draw_line(start,end,paint,4,true)
	var deck := _ring(lift,.068)
	if style == "shop" or style == "cargo":
		var along := deck[(facing+1)%4] - deck[facing]
		var depth := deck[(facing+3)%4] - deck[facing]
		for k in 2:
			var origin := deck[facing] + along*(.04+k*.49) + depth*.07
			var w := along*.43
			var d := depth*.86
			_panel([origin,origin+w,origin+w+d,origin+d],STEEL,2)
			if style == "shop" and k == 1:
				for j in 8:
					var p := origin+d*(.11+j*.11)
					draw_line(p+w*.12,p+w*.88,INK,3,true)
			else:
				for t in [.1,.9]:
					draw_line(origin+w*t,origin+w*t+d,TRIM,2,true)
	elif style=="solar":
		for i in 6:
			for j in 3:
				var u := (deck[(facing+1)%4]-deck[facing])/6.
				var v := (deck[(facing+3)%4]-deck[facing])/3.
				var p := deck[facing]+u*i+v*j
				_panel([p,p+u,p+u+v,p+v],Color("30589b") if (i+j)%3 else Color("597edf"),1.6)
				draw_line(p+v*.12,p+u*.92+v*.12,Color("9ce6ff"),1.2)
	elif style == "fan":
		var fans := 2 if maxf(size_tiles.x,size_tiles.y)>1 else 1
		for k in fans:
			var center := start.lerp(end,(k+.5)/fans) - (start+end)*.5 + Vector2.UP*lift
			draw_set_transform(center,0,Vector2(1,.5))
			draw_circle(Vector2.ZERO,46,INK)
			draw_arc(Vector2.ZERO,44,0,TAU,48,TRIM,3,true)
			for blade in 9:
				var angle := TAU * blade / 9 + rotor_angle
				draw_line(Vector2.from_angle(angle)*9,Vector2.from_angle(angle+.42)*37,STEEL,8,true)
			draw_circle(Vector2.ZERO,9,paint)
			draw_set_transform(Vector2.ZERO)
	else:
		var bars := 5 if style == "seat" else 3
		for i in bars:
			var t := (i+.5)/bars
			var a := deck[facing].lerp(deck[(facing+3)%4],t)
			var b := deck[(facing+1)%4].lerp(deck[(facing+2)%4],t)
			draw_line(a,b,STEEL,4,true)
		for p in deck:
			draw_circle(p,2.3,TRIM)
	var tip := start.lerp(end,.5)
	draw_line(start.lerp(tip,.55),end.lerp(tip,.55),Color("fff1e7"),2,true)


func _equipment(a: Vector2,b: Vector2) -> void:
	var axis := b-a
	var up := Vector2.UP
	match style:
		"charge":
			for i in 4:
				var l := a+axis*(.08+i*.22)
				var r := l+axis*.18
				_band(l,r,14,85,INK)
				for j in 6:
					_band(l,r,20+j*12,8,paint if j<=4-i%3 else STEEL,.15)
				_band(l,r,93,4,Color.WHITE,.34)
		"route":
			_band(a,b,22,117,INK)
			for j in 2:
				var hue := MINT if j==0 else ROSE
				var path := PackedVector2Array()
				for i in 6:
					var z: float = [[48,48,83,83,116,116],[112,112,112,57,57,57]][j][i]
					path.append(a+axis*(.13+i*.148)+up*z)
				draw_polyline(path,hue,5,true)
				for k in [0,2,5]:
					draw_circle(path[k],7,INK)
					draw_circle(path[k],4,Color.WHITE)
			_band(a,b,30,4,TRIM,.32)
		"capsule":
			_band(a,b,59,74,INK)
			for i in 4:
				for j in 3:
					var pos := a+axis*(.21+i*.19)+up*(73+j*21)
					draw_circle(pos,8,[paint,ROSE,MINT,GOLD][(i+2*j)%4])
					draw_circle(pos+Vector2(-2,-3),2,Color.WHITE)
			_band(a,b,22,22,INK,.24)
			_band(a,b,38,4,paint,.28)
		"pipe":
			for h: int in [24,50]:
				var l := a+axis*.08+up*h
				var r := b-axis*.08+up*h
				draw_line(l,r,INK,22,true)
				draw_line(l,r,paint.darkened(.35),16,true)
				draw_line(l+up*4,r+up*4,MINT,4,true)
				for t in [.1,.5,.9]:
					var p := l.lerp(r,t)
					draw_line(p-up*11,p+up*11,TRIM,8,true)
		"solar":
			_band(a,b,17,27,INK)
			for i in 8:
				var p := a+axis*(.11+i*.10)+up*22
				draw_line(p,p+axis*.045+up*18,paint,5,true)
		"bass":
			for h: int in [42,103]:
				var center := a+axis*.5+up*h
				draw_set_transform(center,0,Vector2(.85,1.))
				draw_circle(Vector2.ZERO,30,INK)
				draw_arc(Vector2.ZERO,24,0,TAU,24,paint,3,true)
				draw_circle(Vector2.ZERO,18,STEEL)
				draw_circle(Vector2.ZERO,11,INK)
				draw_circle(Vector2.ZERO,6,paint)
				draw_set_transform(Vector2.ZERO)
