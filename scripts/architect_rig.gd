extends AnimatedSprite2D
## District 00's conductor builds the city from a single floating cell.
## The atlas is drawn at 12 px per rig unit, with separate mirrored pairs.
const ATLAS = preload("res://art/architect/ghostline.svg")
const REGIONS := {
	"mask":Rect2(0,0,256,256), "mantle":Rect2(264,0,224,352),
	"spire":Rect2(496,0,104,288), "core":Rect2(616,0,184,184),
	"palm":Rect2(0,288,160,192), "fist":Rect2(504,304,160,192),
	"point":Rect2(680,304,160,192)
}
const INK := Color("10091f")
const ROSE := Color("ff278d")
const ICE := Color("52f6ff")
const GOLD := Color("ffc565")
const HOT := Color("fff3ce")
const HUB := Vector2(0,-80)
const Blend = preload("res://scripts/pose_blend.gd")
var parts := {}
var time := 0.
var outgoing := {}
var settle := 0.
var stance := "arrival"
var progress := 0.
var split := false
var look := 0.
var burst := 0.
var open := 0.
var expose := 0.
var charge := 0.
var collapse := 0.
var sparks := Node2D.new()


func _ready():
	scale = Vector2.ONE*2.5
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	for key in ["spire","mantle","mask","palm","core"]:
		var count := 6 if key=="spire" else (4 if key=="palm" else (2 if key=="mantle" else 1))
		for i in count:
			var part := Sprite2D.new()
			part.name = key+str(i)
			part.texture = ATLAS
			part.region_enabled = true
			part.region_filter_clip_enabled = true
			part.use_parent_material = true
			part.flip_h = i%2==1
			add_child(part)
			parts[part.name] = part
			_plate(part,key)
	sparks.name = "Signal"
	sparks.draw.connect(_signal)
	add_child(sparks)
	pose("arrival",0.,false,0.,0.)


func _plate(part: Sprite2D, key: String):
	var r: Rect2 = REGIONS[key]
	part.region_rect = Rect2(r.position*3.,r.size*3.)
	part.scale = Vector2.ONE/12.


func pose(action: String, ratio: float, phase_two: bool, direction: float, delta: float):
	time += delta
	if stance!=action:
		outgoing.clear()
		settle = 0. if action=="defeat" else .16
		for piece in parts.values():
			outgoing[piece] = piece.transform
	settle = maxf(0.,settle-delta)
	stance = action
	progress = clampf(ratio,0.,1.)
	split = phase_two
	look = lerpf(look,clampf(direction,-1.,1.),1.-exp(-8.*delta))
	burst = maxf(0.,burst-delta*4.)
	open = smoothstep(.12,.88,progress) if action=="arrival" else 1.
	collapse = progress if action=="defeat" else 0.
	expose = sin(progress*PI) if action=="rebuild" else 0.
	charge = sin(progress*PI) if action in ["columns","zoning","erase","fold"] else 0.
	var bow := 11. if action=="stunned" else 0.
	var lift := 2.3*sin(time*2.7)+bow+5.*burst
	var spread := 1. if split else 0.
	# Towers rise from the track in three pairs and fan out for phase II.
	for i in 6:
		var s := -1 if i%2==0 else 1
		var n := floori(i/2.)
		var wing: Sprite2D = parts["spire"+str(i)]
		var raised := smoothstep(.12+n*.09,.66+n*.09,progress) if action=="arrival" else 1.
		var x := 27.+n*12.+expose*12.+spread*5.+charge*3.
		wing.position = Vector2(s*x*raised,-101.+n*12.+lift*.44+sin(time*3+n)*2.+(1.-raised)*70.-spread*6.)
		wing.rotation = s*(.14+n*.29+spread*.19+charge*.15)*raised
		wing.modulate = Color.WHITE.lerp(Color("ff89cc"),.47*spread)
		wing.modulate.a = raised
	for i in 2:
		var s := i*2-1
		var coat: Sprite2D = parts["mantle"+str(i)]
		coat.position = Vector2(s*(17.+expose*10.+spread*2.+(1.-open)*34.),-47.+lift+(1.-open)*16.)
		coat.rotation = s*(.035*sin(time*2.)+expose*.21)
		coat.modulate.a = open
	var head: Sprite2D = parts.mask0
	head.position = Vector2(look*3.5,-103.+lift-expose*6.-(1.-open)*30.)
	head.rotation = look*.07+bow*.012
	head.modulate.a = smoothstep(.2,.82,open)
	var core: Sprite2D = parts.core0
	core.position = Vector2(0,-50.+lift*.75+sin(time*4.)*1.4-expose*5.)
	core.rotation = .06*sin(time*2.7)+.17*burst
	core.scale = Vector2.ONE*(.9+.04*sin(time*4.)+expose*.62+burst*.12)/12.
	core.modulate = Color("8879ab") if action=="stunned" else Color.WHITE
	core.modulate.a = smoothstep(.0,.29,progress) if action=="arrival" else 1.
	for i in 4: _hand(i,lift)
	for part in parts.values():
		if settle>0.:
			var t := 1.-settle/.16
			var blend := Blend.ease_pose(t if part.name.begins_with("palm") else t/.8)
			part.transform = outgoing[part].interpolate_with(part.transform,blend)
		if collapse>0.:
			var away: Vector2 = part.position-HUB
			part.position += away*(.63*sin(collapse*PI)-collapse*collapse)+Vector2.DOWN*29.*collapse
			part.rotation += signf(away.x)*collapse*1.65
			part.scale *= 1.-smoothstep(.26,1.,collapse)
	modulate.a = 1.-smoothstep(.64,1.,collapse)
	queue_redraw()
	sparks.queue_redraw()


func _hand(i: int, lift: float):
	var s := i%2*2-1
	var upper := i<2
	var hand: Sprite2D = parts["palm"+str(i)]
	var point := Vector2(72. if upper else 57.,-87. if upper else -34.)
	point += Vector2(sin(time*2.6+i)*2.,cos(time*3+i)*3.+lift*.38)
	var pose_id := "palm" if upper else "fist"
	var angle := .37 if upper else 1.04
	match stance:
		"columns":
			point.y += -charge*30.+burst*44.
			angle = .16+burst*1.04
			pose_id = "fist"
		"zoning":
			point += Vector2(15.,-19.)*charge
			angle = .46 if upper else 1.85
			pose_id = "point"
		"erase":
			point += Vector2(-24. if upper else 12.,-43. if upper else -24.)*charge
			angle = .1 if upper else 1.64
			pose_id = "palm"
		"fold":
			point.y += sin(progress*TAU+i)*19.
			angle = 1.12+cos(progress*TAU+i)*.52
			pose_id = "point"
		"rebuild":
			point = point.lerp(Vector2(42.,-77. if upper else -25.),expose)
			angle = -.81 if upper else -2.22
			pose_id = "palm"
		"stunned":
			point.y += 19.
			angle = 2.73
			pose_id = "fist"
	_plate(hand,pose_id)
	hand.scale *= .92 if upper else .94
	point.x *= s
	hand.position = Vector2(0,-50).lerp(point,open)
	hand.rotation = s*(angle+burst*.33)
	hand.modulate.a = smoothstep(.33,.85,open)


func _draw():
	# A railway clock with two concentric lines and twelve station stops.
	var r := 64.+(5. if split else 0.)+expose*7.
	var ink := ROSE if split else GOLD
	var track := 1.-smoothstep(.0,.94,progress) if stance=="arrival" else 0.
	var dial := 1.-track
	if stance=="arrival":
		for s in [-1,1]:
			var near := Vector2(s*40.,-1.)
			var far := Vector2(s*9.,-59.)
			var tip := near.lerp(far,smoothstep(0.,.27,progress))
			draw_line(near,tip,Color(ICE,track),1.5,true)
			for j in 6:
				var p := near.lerp(tip,(j+fposmod(time*7.,1.))/6.)
				draw_line(p,p-Vector2(s*4.,0),Color(HOT,track),1.6,true)
	for s in [-1,1]:
		var a := PI*.5 - PI*dial if s<0 else PI*.5
		draw_arc(HUB,r,a,a+PI*dial,64,INK,5.,true)
		draw_arc(HUB,r,a,a+PI*dial,64,Color(ink,.92),1.6,true)
		draw_arc(HUB,r-4.,a,a+PI*dial,64,Color(ICE,.68),.8,true)
	for i in 60:
		if i%5==0: continue
		var v := Vector2.UP.rotated(TAU*i/60.)
		draw_line(HUB+v*(r-2.),HUB+v*(r+1.),Color(HOT,dial*.8),.8,true)
	for i in 12:
		var v := Vector2.UP.rotated(TAU*i/12.)
		var p := HUB+v*r
		var strong := i%3==0
		draw_line(p-v*3.,p+v*(6. if strong else 2.),Color(ink,dial),2.,true)
		draw_circle(p,3.7 if strong else 2.8,Color(INK,dial))
		draw_circle(p,2.3 if strong else 1.35,Color(HOT,dial))
	# Three corrupted chips slot into the dial at midnight.
	for i in range(-1,2):
		var angle := i*PI/6.+(1.-dial)*TAU+collapse*TAU*.4
		var center := HUB+Vector2.UP.rotated(angle)*(r+10.+track*36.)
		draw_set_transform(center,angle)
		for pin in [-1,0,1]:
			draw_line(Vector2(-9,pin*3),Vector2(9,pin*3),GOLD,1.6,true)
		draw_rect(Rect2(-8,-8,16,16),INK)
		draw_rect(Rect2(-6,-6,12,12),ROSE if i else GOLD,false,1.2)
		draw_colored_polygon([Vector2.UP*4,Vector2.RIGHT*4,Vector2.DOWN*4,Vector2.LEFT*4],ROSE)
		draw_circle(Vector2.ZERO,1.6,HOT)
	draw_set_transform(Vector2.ZERO)
	for i in 4:
		var end: Vector2 = parts["palm"+str(i)].position
		var cable := PackedVector2Array()
		for j in 13:
			var w := j/12.
			cable.append(Vector2(0,-66).lerp(end,w)+Vector2.DOWN*sin(w*PI)*18.)
		draw_polyline(cable,Color(INK,open),5.,true)
		draw_polyline(cable,Color(ink,open),1.5,true)


func _signal():
	# Keep the city upright while its reticle rotates, and leave the
	# silhouette exposed when interrupting Rebuild is possible.
	var at: Vector2 = parts.core0.position
	if stance=="stunned":
		for s in [-1,1]:
			sparks.draw_line(at+Vector2(-11,s*11),at+Vector2(11,-s*11),INK,6.,true)
			sparks.draw_line(at+Vector2(-11,s*11),at+Vector2(11,-s*11),ROSE,3.,true)
		return
	if stance=="rebuild" or burst>0.:
		for i in 4:
			var a := time*2.+i*PI*.5
			var r := 24.+expose*14.+burst*6.
			sparks.draw_arc(at,r,a,a+1.18,24,INK,4.,true)
			sparks.draw_arc(at,r,a,a+1.18,24,ICE if i%2 else ROSE,2.,true)
	var pulse := .5+.5*sin(time*4.)
	var eye: Sprite2D = parts.mask0
	sparks.draw_set_transform_matrix(eye.transform)
	for side in [-1,1]:
		var p := Vector2(side*108.,139.)
		var energy := (.54+pulse*.23+charge*.21)*eye.modulate.a
		for j in 5:
			sparks.draw_circle(p,32.+j*17.,Color(ROSE,energy*.17))
		var lens := PackedVector2Array([Vector2(157*side,98),Vector2(50*side,158),Vector2(91*side,156),Vector2(129*side,137)])
		sparks.draw_colored_polygon(lens,Color(HOT,eye.modulate.a))
		var end := p+Vector2(side*(140.+charge*108.),-36.)
		sparks.draw_line(p,end,Color(Color("ff86c7"),energy),12.,true)
		if split:
			sparks.draw_line(end,end+Vector2(side*96,-68.),Color(ICE,energy),13.,true)
	sparks.draw_set_transform(Vector2.ZERO)

