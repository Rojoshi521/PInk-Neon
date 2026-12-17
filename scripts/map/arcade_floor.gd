extends Node2D
const Grid = preload("res://scripts/map/cell_grid.gd")
const CHUTES := [Vector2i(1,4),Vector2i(4,1),Vector2i(7,4),Vector2i(4,7)]
const RELAYS := [Vector2i(2,2),Vector2i(6,2),Vector2i(6,6),Vector2i(2,6)]
const CYAN := Color("4cf4fa")
const GOLD := Color("ffbb42")
const RED := Color("ff355f")
const PURPLE := Color("b664ff")
const DARK := Color("100f24")
var arena: String
var disabled := {}

static func pos(t: Vector2i) -> Vector2:
	return Grid.project(t.x-4,t.y-4)

static func tile(p: Vector2) -> Vector2i:
	return Vector2i(roundi((p.x/Grid.W+p.y/Grid.H)*.5)+4,roundi((p.y/Grid.H-p.x/Grid.W)*.5)+4)

static func diamond(p: Vector2, f: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for v in [Vector2(0,-Grid.H),Vector2(Grid.W,0),Vector2(0,Grid.H),Vector2(-Grid.W,0),Vector2(0,-Grid.H)]:
		pts.append(p+v*f)
	return pts

func _draw() -> void:
	var pit := arena=="pinch"
	var neon := RED if pit else CYAN
	for x in 9:
		for y in 9:
			var t := Vector2i(x,y)
			var p := pos(t)
			var belt := x==4 or y==4
			var shade := Color("302137") if pit else Color("201937")
			if (x/2+y/2)%2: shade = shade.lightened(.075)
			draw_colored_polygon(diamond(p,.99),Color(DARK if belt else shade,.84))
			draw_polyline(diamond(p,.97),Color(neon,.28),2,true)
			if belt:
				var axis := Vector2(1,.5 if y==4 else -.5)
				var cross := Vector2(1,-axis.y)
				for i in range(-3,4):
					var a := p+axis*i*21
					if pit:
						draw_line(a-cross*57,a+cross*57,Color("594756"),9,true)
					else:
						draw_line(a-cross*22,a+cross*22,Color(PURPLE,.42),5,true)
				for s in [-1,1]:
					draw_line(p+cross*s*64-axis*77,p+cross*s*64+axis*77,GOLD if pit else PURPLE,4,true)
			elif not pit:
				# Printed traces on the glass rather than opaque decals over relays.
				if t not in RELAYS:
					var dir := Vector2(1,.5 if (x+y)%2 else -.5)
					var turn := Vector2(1,-dir.y)
					for k: int in [-1,1]:
						var start := p-dir*77+turn*k*28
						var end := p+dir*(18+k*22)+turn*k*28
						draw_polyline([start,end,end+turn*18],Color(PURPLE,.31),4,true)
						draw_circle(end+turn*18,6,Color(CYAN,.45),false,3.)
			else:
				var stamp := Color(GOLD,.47)
				if (x+y)%3==0:
					draw_circle(p,33,stamp,false,4,true)
					draw_circle(p,25,stamp,false,3,true)
					draw_colored_polygon(diamond(p,.11),stamp)
				else:
					for r in [30,21]:
						draw_polyline(diamond(p,r/154.),stamp,4,true)
	for t in (CHUTES if pit else RELAYS):
		var p := pos(t)
		var c := GOLD if pit else CYAN
		if disabled.has(t): c = Color("66617a")
		draw_colored_polygon(diamond(p,.81),DARK)
		draw_polyline(diamond(p,.76),Color(c,.18),21,true)
		draw_polyline(diamond(p,.76),c,5,true)
		if pit:
			for s in [-1,1]:
				draw_polyline([p+Vector2(s*29,-23),p+Vector2(s*49,-12),p+Vector2(s*49,12),p+Vector2(s*29,23)],c,10,true)
			draw_circle(p,14,RED if not disabled.has(t) else DARK)
		else:
			draw_rect(Rect2(p-Vector2(23,9),Vector2(46,23)),PURPLE)
			for s in [-1,1]: draw_line(p+Vector2(12*s,-8),p+Vector2(12*s,-26),c,7)
			draw_line(p+Vector2(0,13),p+Vector2(0,27),c,8)
	for f in [8.85,8.96]:
		draw_polyline(diamond(Vector2.ZERO,f),neon,5,true)
	# Signs and prize cabinets sit beyond the playable edge.
	for s in [-1,1]:
		for i in 9:
			var base := Vector2(s*(i+.5)*Grid.W,(i-8.5)*Grid.H)
			draw_set_transform_matrix(Transform2D(Vector2(1,s*.5),Vector2.DOWN,base))
			var signboard := i in [2,6]
			var rect := Rect2(-74,-131,148,126)
			draw_rect(rect,DARK)
			draw_rect(rect,neon,false,4)
			draw_rect(rect.grow(-10),Color("492443") if pit else Color("272451"))
			if signboard:
				draw_string(ThemeDB.fallback_font,Vector2(-71,-61),"JACKPOT" if pit else "ON AIR",HORIZONTAL_ALIGNMENT_CENTER,142,27,GOLD if pit else RED)
				for j in 7: draw_circle(Vector2(-54+j*18,-31),4,neon)
			elif pit:
				for j in 8:
					var at := Vector2((j%4)*28-42,-36-(j/4)*23)
					draw_circle(at,13,[GOLD,PURPLE,RED,CYAN][(i+j*3+j/4)%4])
					draw_circle(at-Vector2(4,5),4,Color.WHITE)
				draw_polyline([Vector2(0,-120),Vector2(0,-95),Vector2(-17,-85),Vector2(-10,-76)],GOLD,5)
				draw_polyline([Vector2(0,-95),Vector2(17,-85),Vector2(10,-76)],GOLD,5)
			else:
				for j in 8: draw_line(Vector2(-52,-110+j*11),Vector2(52,-110+j*11),Color("473578"),4)
				for j in [-1,1]: draw_line(Vector2(j*32,-89),Vector2(j*18,-75),neon,7)
				draw_arc(Vector2(0,-65),19,.1,PI-.1,14,neon,5)
	draw_set_transform(Vector2.ZERO)
