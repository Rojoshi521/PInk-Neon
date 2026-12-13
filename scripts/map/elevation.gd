extends Node2D
## The workshop, previews and gameplay use the same projected corners.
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
	"span": ["Span", 4, 1, 0, "truss"],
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
	"ramp": ["Ramp", 1, 1, 2, "slope"],
	"wide": ["Wide ramp", 1, 2, 2, "slope"],
	"stairs": ["Stairs", 1, 1, 2, "stairs"],
	"steps": ["Wide steps", 1, 2, 2, "stairs"],
	"link": ["Ramp", 1, 1, 3, "slope"],
	"flight": ["Steps", 1, 1, 3, "stairs"],
	"join": ["Wide", 1, 2, 3, "slope"],
}
const AXES := [Vector2.UP, Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT]
const LIGHTS := [Color("53eee9"), Color("ff599f"), Color("ffb347"), Color("ae91ff")]
const INK := Color("090f21")
const Ground = preload("res://scripts/map/city_ground.gd")
const FINISH := {"glass":"roof", "shop":"vents", "shutter":"metal", "slab":"paving",
	"cargo":"steel", "truss":"grille", "slope":"tar", "stairs":"metal"}
var suspended := false
var style: String
var level: int
var start_level: int
var length_tiles: int
var width_tiles: int
var along: Vector2
var across: Vector2
var light: Color
var base := PackedVector2Array()
var top := PackedVector2Array()


static func catalog() -> Dictionary:
	var entries := {}
	for tier in range(1, 5):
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
	return "%s   %d×%d" % [caption(key), tier if part[3] == 2 else part[1], part[2]]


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
		var here := tile + Vector2.ONE * (tier * STEP / 128.0) if projected else tile
		var dist := (here - Vector2(pr[1],pr[2])).abs()
		var half := footprint(key,pr[4]) * .5
		if dist.x <= half.x and dist.y <= half.y:
			best = tier
	return best


static func footprint(key: String, turns: int) -> Vector2:
	var part: Array = PARTS[key.substr(5, key.length() - 6)]
	var depth: int = int(key.right(1)) if part[3] == 2 else part[1]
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
	length_tiles = level if part[3] == 2 else part[1]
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
	return Vector2(128 * (tile.x - tile.y), 64 * (tile.x + tile.y) - lift)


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
	var bays := roundi(absf(a.x - b.x) / 64)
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
	draw_line(d + Vector2.DOWN * 4, c + Vector2.DOWN * 4, INK, 7)
	draw_line(d + Vector2.DOWN * 4, c + Vector2.DOWN * 4, light, 2, true)


func _surface_tiles() -> void:
	# Project the existing street materials onto the raised plane.
	var tile: Array = Ground.TILES[FINISH[style]]
	var texture := Ground.Art.texture(tile[0] + ".jpg")
	var uv := PackedVector2Array()
	for k in range(1,9,2):
		uv.append(Vector2(tile[k],tile[k+1]) / texture.get_size())
	var tint := Color(.68,.69,.83)
	if style == "truss" or style == "cargo":
		tint = Color(.62,.63,.81)
	for i in length_tiles:
		for j in width_tiles:
			var u := float(i) / length_tiles
			var v := float(j) / width_tiles
			var end := float(i+1) / length_tiles
			var side := float(j+1) / width_tiles
			var quad := PackedVector2Array([project(u,v),project(end,v),project(end,side),project(u,side)])
			draw_colored_polygon(quad, tint, uv, texture)


func _draw() -> void:
	if not suspended:
		_face(base, Color("0d0c20"))
	for i in 4:
		var j := (i + 1) % 4
		if base[i].x > base[j].x:
			if suspended:
				_face([top[i], top[j], top[j]+Vector2.DOWN*10, top[i]+Vector2.DOWN*10], INK)
			else:
				_wall(base[i], base[j], top[j], top[i])
	_face(top, Color("4e506b"), 3)
	_surface_tiles()
	var count := length_tiles * (6 if style == "stairs" else 2)
	var rows := width_tiles * 2
	for i in count:
		for j in rows:
			var u := float(i) / count
			var v := float(j) / rows
			var end := float(i + 1) / count
			var side := float(j + 1) / rows
			var a := project(u,v)
			var b := project(end,v)
			var color := Color("49638999") if (i+j)%2 == 0 else Color("334e7399")
			_face([a,b,project(end,side),project(u,side)], color, 1.5)
			draw_line(a, project(u,side), Color("859cc0"), 2 if style == "stairs" else 1, true)
			if style == "stairs":
				var step := Vector2.DOWN * 4
				var edge := project(u, side)
				_face([a,edge,edge+step,a+step], Color("17162d"))
				draw_line(a,edge,Color("a0a1bc"),1.8,true)
			else:
				draw_circle(a.lerp(b,.12).lerp(project(u,side),.12), 1.8, INK)
	# Recessed channels and interrupted enamel stripes keep the deck
	# readable from every direction without raising the ends.
	for side in [.10,.90]:
		draw_line(project(0,side),project(1,side),INK,4,true)
		for i in length_tiles:
			var a := project((i+.24)/length_tiles,side)
			var b := project((i+.76)/length_tiles,side)
			draw_line(a,b,Color("92adce"),2,true)
			for p in [a,b]:
				draw_circle(p,3,INK)
				draw_circle(p,1.5,light)
	for side in [.042, .958]:
		var a := project(0, side)
		var b := project(1, side)
		draw_line(a,b,INK,11,true)
		draw_line(a,b,Color(light,.19),17,true)
		draw_line(a,b,light,4,true)
		for i in length_tiles:
			var t := (i + .5) / length_tiles
			draw_line(a.lerp(b,t-.06/length_tiles), a.lerp(b,t+.06/length_tiles),light.lightened(.5),4,true)
	if start_level < level:
		for i in length_tiles:
			var u := (i + .5) / length_tiles
			for offset in [-.09,.09]:
				var x: float = u + offset / length_tiles
				var mark := PackedVector2Array([project(x-.09/length_tiles,.32),project(x+.04/length_tiles,.5),project(x-.09/length_tiles,.68)])
				draw_polyline(mark, INK, 10, true)
				draw_polyline(mark, light, 6, true)
	else:
		for k in level:
			var v := .12 + k * .07 / width_tiles
			draw_line(project(.07/length_tiles,v), project(.19/length_tiles,v), light, 4, true)
