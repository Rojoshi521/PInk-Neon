extends Node2D
## The workshop, previews and gameplay use the same projected corners.
const Grid = preload("res://scripts/map/cell_grid.gd")
const STEP := 54.0
const PREFIX := "rise:"
const GROUPS := ["Platforms", "Walkable roofs", "Ramps & stairs", "Level links"]
# Name, length along the arrow, width, group, wall treatment.
const PARTS := {
	"pad": ["Pad", 1, 1, 0, "slab"],
	"dock": ["Dock", 2, 1, 0, "cargo"],
	"plaza": ["Plaza", 2, 2, 0, "slab"],
	"walk": ["Skywalk", 3, 1, 0, "truss"],
	"yard": ["Yard", 3, 2, 0, "cargo"],
	"span": ["Footbridge", 4, 1, 0, "truss"],
	"court": ["Court", 3, 3, 0, "slab"],
	"terrace": ["Terrace", 3, 2, 0, "glass"],
	"market": ["Market", 3, 2, 0, "shop"],
	"wharf": ["Wharf", 4, 2, 0, "cargo"],
	"square": ["Square", 4, 4, 0, "slab"],
	"concourse": ["Concourse", 4, 3, 0, "glass"],
	"terminal": ["Terminal", 5, 3, 0, "shutter"],
	"commons": ["Commons", 5, 5, 0, "slab"],
	"kiosk": ["Kiosk", 1, 1, 1, "shop"],
	"mall": ["Shops", 2, 1, 1, "shop"],
	"block": ["Offices", 2, 2, 1, "glass"],
	"hangar": ["Hangar", 3, 2, 1, "shutter"],
	"tower": ["Tower", 1, 2, 1, "glass"],
	"ramp": ["Steel stairs", 1, 1, 2, "slope"],
	"stairwell": ["Compact stairs", 2, .78, 2, "stairs"],
	"wide": ["Wide steel", 1, 2, 2, "slope"],
	"stairs": ["City stairs", 1, 1, 2, "stairs"],
	"steps": ["Wide steps", 1, 2, 2, "stairs"],
	"link": ["Steel stairs", 1, 1, 3, "slope"],
	"flight": ["Steps", 1, 1, 3, "stairs"],
	"join": ["Wide", 1, 2, 3, "slope"],
}
const AXES := [Vector2.UP, Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT]
const LIGHTS := [Color("53eee9"), Color("ff599f"), Color("ffb347"), Color("ae91ff"), Color("a6ec65"), Color("64bcff")]
const MAX_LEVEL := 6
const INK := Color("090f21")
const Ground = preload("res://scripts/map/city_ground.gd")
const FINISH := {"glass":"roof", "shop":"vents", "shutter":"metal", "slab":"paving",
	"cargo":"steel", "truss":"platform"}
var suspended := false
var style: String
var level: int
var start_level: int
var length_tiles: int
var width_tiles: float
var along: Vector2
var across: Vector2
var light: Color
var base := PackedVector2Array()
var top := PackedVector2Array()


static func catalog() -> Dictionary:
	var entries := {}
	for tier in range(1, MAX_LEVEL + 1):
		for kind in PARTS:
			var group: int = PARTS[kind][3]
			if group == 3 and tier == 1:
				continue
			var key: String = PREFIX + kind + str(tier)
			entries[key] = GROUPS[group]
	return entries


static func caption(key: String) -> String:
	var part: Array = PARTS[key.substr(5, key.length() - 6)]
	var tier := int(key.right(1))
	var label := "%d→%d" % [tier - 1, tier] if part[3] == 3 else "L%d" % tier
	return "%s %s" % [part[0], label]


static func label(key: String) -> String:
	var part: Array = PARTS[key.substr(5, key.length() - 6)]
	var tier := int(key.right(1))
	return "%s   %d×%s" % [caption(key), footprint(key,1).x, str(part[2])]


static func can_suspend(key: String) -> bool:
	return key.begins_with(PREFIX) and PARTS[key.substr(5,key.length()-6)][3] != 2


static func is_span(pr: Array) -> bool:
	return pr.size() > 5 and can_suspend(pr[0]) and pr[5]


## Find the topmost flat walking surface. For pointer input, undo the
## vertical visual offset before testing the actual tile footprint.
static func deck_at(props: Array, tile: Vector2, projected := false) -> int:
	var best := 0
	for pr in props:
		var key: String = pr[0]
		if not key.begins_with(PREFIX) or PARTS[key.substr(5,key.length()-6)][3] >= 2:
			continue
		var tier := int(key.right(1))
		if tier <= best:
			continue
		var here := tile + Vector2.ONE * (tier * STEP / Grid.W) if projected else tile
		var dist := (here - Vector2(pr[1],pr[2])).abs()
		var half := footprint(key,pr[4]) * .5
		if dist.x <= half.x and dist.y <= half.y:
			best = tier
	return best


static func footprint(key: String, turns: int) -> Vector2:
	var part: Array = PARTS[key.substr(5, key.length() - 6)]
	var depth: int = int(key.right(1)) if part[3] == 2 and part[1] == 1 else part[1]
	return Vector2(depth, part[2]) if turns % 2 else Vector2(part[2], depth)


func setup(key: String, turns: int) -> void:
	var part: Array = PARTS[key.substr(5, key.length() - 6)]
	level = int(key.right(1))
	start_level = level
	if part[3] == 2:
		start_level = 0
	elif part[3] == 3:
		start_level = level - 1
	style = part[4]
	length_tiles = int(footprint(key,1).x)
	width_tiles = part[2]
	light = LIGHTS[level - 1]
	along = AXES[turns]
	across = AXES[(turns + 1) % 4]
	for corner in [Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN]:
		base.append(project(corner.x, corner.y, false))
		top.append(project(corner.x, corner.y, true))


func project(u: float, v: float, raised := true) -> Vector2:
	var tile := along * (u - .5) * length_tiles + across * (v - .5) * width_tiles
	var lift := lerpf(start_level, level, u) * STEP if raised else 0.0
	return Grid.project(tile.x, tile.y) - Vector2(0, lift)


func get_rect() -> Rect2:
	var bounds := Rect2()
	for p in base + top:
		bounds = bounds.expand(p)
	return bounds


func contains_point(p: Vector2) -> bool:
	return Geometry2D.is_point_in_polygon(p, top if suspended else Geometry2D.convex_hull(base + top))


func _face(points: PackedVector2Array, color: Color, stroke := 0.0) -> void:
	draw_colored_polygon(points, color)
	if stroke > 0:
		var edge := points.duplicate()
		edge.append(edge[0])
		draw_polyline(edge, INK, stroke, true)


func _wall(a: Vector2, b: Vector2, c: Vector2, d: Vector2) -> void:
	# a,b are the bottom edge. d,c are its upper corners.
	if a == d and b == c:
		return
	var shade := Color("435474") if a.y < b.y else Color("263552")
	_face(Geometry2D.convex_hull(PackedVector2Array([a,b,c,d])).slice(0,-1), shade, 3)
	var bays := roundi(absf(a.x - b.x) / Grid.H)
	for i in bays:
		var left := (i + .07) / bays
		var right := (i + .93) / bays
		var bl := a.lerp(b, left)
		var br := a.lerp(b, right)
		var tl := d.lerp(c, left)
		var tr := d.lerp(c, right)
		if minf(bl.y - tl.y, br.y - tr.y) < 16:
			continue
		bl.y -= 5
		br.y -= 5
		tl.y += 9
		tr.y += 9
		_face([bl, br, tr, tl], shade.darkened(.3), 2)
		match style:
			"glass", "shop":
				for row in level:
					var y := (row + .13) / level
					var end := (row + .85) / level
					var glow := Color("ffb76b") if (row + i) % 3 == 0 else light
					if style == "glass" and (i + row * 3) % 4 == 1:
						glow = Color("374562")
					var pane := PackedVector2Array([tl.lerp(bl,y), tr.lerp(br,y), tr.lerp(br,end), tl.lerp(bl,end)])
					draw_polygon(pane, PackedColorArray([glow, glow.darkened(.12), glow.darkened(.65), glow.darkened(.46)]))
					draw_line(pane[0], pane[1], glow.lightened(.28), 3, true)
					draw_line(pane[0].lerp(pane[3],.64),pane[1].lerp(pane[2],.64), INK, 2)
					draw_line(pane[3],pane[2], INK, 3)
					if style == "shop" and row == 0:
						draw_line(tl,tr, INK, 9)
						draw_line(tl,tr, light, 5, true)
				draw_line((tl+tr)/2, (bl+br)/2, INK, 4)
			"shutter", "cargo":
				var count := level * 4
				for slat in count:
					var t := (slat + .5) / count
					draw_line(tl.lerp(bl,t), tr.lerp(br,t), Color("514e6c"), 4)
				draw_line(tl, tr, light, 3)
			"truss":
				draw_line(tl, br, Color("716887"), 5)
				draw_line(tr, bl, Color("595575"), 5)
			_:
				draw_line(tl, bl, Color("65627f"), 3)
				draw_line(tl.lerp(bl,.18), tr.lerp(br,.18), shade.lightened(.12), 2)
				# Utility bays on the street-facing retaining walls.
				var height := minf(bl.y-tl.y, br.y-tr.y)
				if height > 40:
					var left_inset := bl.lerp(br,.16)-Vector2.DOWN*10
					var right_inset := bl.lerp(br,.84)-Vector2.DOWN*10
					var h := Vector2.UP*minf(38,height-18)
					if i%3 == 1:
						_face([left_inset,right_inset,right_inset+h,left_inset+h],INK,3)
						for j in 5:
							var offset := h*(j+.5)/5
							draw_line(left_inset+offset,right_inset+offset,Color("59617d"),3,true)
					else:
						for p in [left_inset,right_inset]:
							draw_circle(p,2,INK)
							draw_circle(p+h,2,INK)
				if height > 83:
					var offset := Vector2.UP*62
					draw_line(bl+offset,br+offset,INK,10,true)
					draw_line(bl+offset,br+offset,Color("77768e"),4,true)
					if i%3 == 0:
						draw_line(bl.lerp(br,.3)+offset,bl.lerp(br,.7)+offset,light,5,true)
	draw_line(d + Vector2.DOWN * 4, c + Vector2.DOWN * 4, INK, 7)
	draw_line(d + Vector2.DOWN * 4, c + Vector2.DOWN * 4, light, 2, true)


func _surface_tiles() -> void:
	# Project the existing street materials onto the raised plane.
	var tile: Array = Ground.TILES["platform" if suspended else FINISH[style]]
	var texture := Ground.Art.texture(tile[0] + ".jpg")
	var uv := PackedVector2Array()
	for k in range(1,9,2):
		uv.append(Vector2(tile[k],tile[k+1]) / texture.get_size())
	var tint := Color(.51,.53,.69)
	if suspended or style == "truss":
		tint = Color(.48,.52,.68)
	for i in length_tiles:
		for j in int(width_tiles):
			var u := float(i) / length_tiles
			var v := float(j) / width_tiles
			var end := float(i+1) / length_tiles
			var side := float(j+1) / width_tiles
			var quad := PackedVector2Array([project(u,v),project(end,v),project(end,side),project(u,side)])
			draw_colored_polygon(quad, tint, uv, texture)


# Trim follows the same projected coordinates as the walkable plane.
func _strip(u: float, v: float, end: float, side: float, color: Color, width: float) -> void:
	draw_line(project(u,v), project(end,side), color, width, true)


func _girder(a: Vector2, b: Vector2, longitudinal: bool) -> void:
	# Keep the whole structure below the deck, including at open ports.
	var drop := Vector2.DOWN * (29 if longitudinal else 13)
	_face([a,b,b+drop,a+drop], Color("15162b"), 3)
	draw_line(a+drop,b+drop,Color("454560"),4,true)
	if not longitudinal:
		return
	var bays := length_tiles*3
	for i in bays:
		var p := a.lerp(b,float(i)/bays)
		var q := a.lerp(b,float(i+1)/bays)
		var start := p + (drop if i%2 else Vector2.ZERO)
		var end := q + (Vector2.ZERO if i%2 else drop)
		draw_line(start,end,Color("676581"),6,true)
		draw_line(start,end,Color("353650"),3,true)
		if i%3 == 0:
			draw_line(p,p+drop,INK,10,true)
			draw_line(p,p+drop,Color("868099"),5,true)
			draw_circle(p+drop*.65,2,INK)
	draw_line(a+Vector2.DOWN*5,b+Vector2.DOWN*5,INK,9,true)
	draw_line(a+Vector2.DOWN*5,b+Vector2.DOWN*5,light.darkened(.3),3,true)


func _edge_lights() -> void:
	# Flush steel stringers leave the sides open to adjoining decks.
	for edge in [0.,1.]:
		var v := absf(edge-.048/width_tiles)
		_strip(0,v,1,v,INK,13)
		_strip(0,v,1,v,Color("60617a"),8)
		_strip(0,v,1,v,Color("282637"),4)
		for i in length_tiles:
			var u := float(i)/length_tiles
			var a := project(u+.16/length_tiles,v)
			var b := project(u+.84/length_tiles,v)
			draw_line(a,b,Color(light,.24),10,true)
			draw_line(a,b,light,3,true)
			draw_line(a,a.lerp(b,.19),light.lightened(.58),2,true)


func _stairs() -> void:
	# Horizontal tread and vertical riser meet at each successive projected
	# height. Reverse the painter's order when looking down the flight.
	var service := style == "slope"
	var n := length_tiles*(8 if service else 6)
	var rise := Vector2.UP*STEP*(level-start_level)/n
	var ascending_away := along.x+along.y < 0
	var inset := .072/width_tiles
	var tread := Color("59617a") if service else Color("777893")
	for k in n:
		var i := n-k-1 if ascending_away else k
		var u := float(i)/n
		var end := float(i+1)/n
		var a := project(u,inset)
		var b := project(u,1-inset)
		var c := project(end,1-inset)
		var d := project(end,inset)
		if ascending_away:
			_face([a,b,b+rise,a+rise],Color("24233b"))
			draw_line(a,b,INK,2,true)
		_face([a+rise,b+rise,c,d],tread)
		if not ascending_away:
			# From above, the next tread conceals the riser. Keep the nosing visible.
			draw_line(a+rise,b+rise,INK,5,true)
		draw_line(a+rise,b+rise,Color("b3b4c9"),2,true)
		for v in [inset,1-inset]:
			var p := project(u,v)+rise
			var q := project(end,v)
			if (p.x < q.x) == (v == inset):
				_face([p,p-rise,q],Color("36374e"))
		if service:
			draw_line((a+rise).lerp(d,.45),(b+rise).lerp(c,.45),Color("45475d"),1,true)
		if i == 0 or i == n-1:
			draw_line(a+rise,b+rise,Color("f5b560"),3,true)
		elif i%3 == 0 and ascending_away:
			draw_line(a+rise,a.lerp(b,.17)+rise,light,3,true)
			draw_line(b+rise,b.lerp(a,.17)+rise,light,3,true)
	_edge_lights()


func _bridge() -> void:
	# Weathered concrete centre, ribbed steel drainage borders and expansion joints.
	for side in [0.,1.]:
		var v := absf(side-.146/width_tiles)
		_strip(0,v,1,v,INK,14)
		_strip(0,v,1,v,Color("514e65"),10)
		for j in length_tiles*13:
			var u := (j+.5)/(length_tiles*13)
			_strip(u,v-.035/width_tiles,u,v+.035/width_tiles,INK,3)
		var paint := absf(side-.231/width_tiles)
		_strip(0,paint,1,paint,Color("dcc193"),2)
	for i in length_tiles:
		var u := float(i)/length_tiles
		_strip(u,.08,u,.92,INK,4)
		_strip(u+.018/length_tiles,.08,u+.018/length_tiles,.92,Color("8c91a6"),2)
		for j in 3:
			var x := (i+.22+j*.24)/length_tiles
			_strip(x,.5,x+.12/length_tiles,.5,Color("c4c4ce"),3)
	_edge_lights()


func _roof() -> void:
	# Large paving slabs and thin recessed joints. Leave a clear walkable
	# field through the middle, with maintenance details at the corners.
	for i in range(1,length_tiles*2):
		var u := float(i)/(length_tiles*2)
		_strip(u,0,u,1,Color("232637"),2)
		_strip(u+.012/length_tiles,0,u+.012/length_tiles,1,Color("9698b26b"),1)
	for i in range(1,width_tiles*2):
		var v := float(i)/(width_tiles*2)
		_strip(0,v,1,v,Color("222539"),2)
	var du := 1./length_tiles
	var dv := 1./width_tiles
	for side in [0.,1.]:
		var v := absf(side-.058*dv)
		_strip(.05*du,v,1-.05*du,v,INK,5)
		_strip(.05*du,v,1-.05*du,v,Color("868295"),2)
		for edge in [0.,1.]:
			var x := absf(edge-.07*du)
			var y := absf(side-.07*dv)
			_strip(x,y,absf(edge-.32*du),y,light,4)
			_strip(x,y,x,absf(side-.21*dv),light,4)
	if style in ["cargo","shutter"]:
		for side in [0.,1.]:
			for i in length_tiles*5:
				var x := (i+.26)*du/5
				_strip(x,absf(side-.17*dv),x+.095*du,absf(side-.28*dv),Color("e4a366"),6)
	elif length_tiles >= 2:
		for edge in [0.,1.]:
			var x := absf(edge-.26*du)
			var y := absf(edge-.265*dv)
			_face([project(x-.152*du,y-.125*dv),project(x+.152*du,y-.125*dv),
				project(x+.152*du,y+.125*dv),project(x-.152*du,y+.125*dv)],INK,3)
			for i in 6:
				var u := x+(i-2.5)*.048*du
				_strip(u,y-.11*dv,u,y+.11*dv,Color("686a82"),3)


func _draw() -> void:
	if not suspended:
		_face(base, Color("0d0c20"))
	for i in 4:
		var j := (i + 1) % 4
		if base[i].x > base[j].x:
			if suspended:
				_girder(top[i],top[j],i%2 == 0)
			else:
				_wall(base[i],base[j],top[j],top[i])
	_face(top,Color("414259"),3)
	if start_level < level:
		_stairs()
		return
	_surface_tiles()
	if suspended or style == "truss":
		_bridge()
	else:
		_roof()
