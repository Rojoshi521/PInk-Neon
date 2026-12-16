extends "res://scripts/neon_boss_rig.gd"

# The atlas follows Sold Out's flavor order, three cans per row.
const ART := preload("res://art/encore/soda_crew.png")
const GRID := 12
const STEP := GRID+1
const SIZE := 98.
var points := PackedVector2Array()
var uv := PackedVector2Array()
var faces := PackedInt32Array()
var colors := PackedColorArray([Color.WHITE])
var last_flavor := -1

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	points.resize(STEP*STEP)
	for y in GRID:
		for x in GRID:
			var a := y*STEP+x
			faces.append_array(PackedInt32Array([a,a+1,a+STEP,a+1,a+STEP+1,a+STEP]))

func _draw() -> void:
	if last_flavor!=payload:
		last_flavor = payload
		uv.clear()
		var cell := Vector2(payload%3,payload/3)
		for y in STEP:
			for x in STEP:
				uv.append((cell+Vector2(x,y)/GRID)/Vector2(3,2))
	var phase := clock*5.+payload*1.1
	var bob := sin(phase)
	var power := pulse(.34)
	var opening := smoothstep(.45,.76,elapsed) if action=="vend" else 1.
	var landing := sin(PI*clampf((elapsed-.54)/.32,0.,1.)) if action=="vend" else 0.
	var stomp := absf(sin(clock*12.)) if action=="walk" else 0.
	if opening>.5: oval(Vector2.ZERO,36.,8.,Color(.02,.01,.07,.45*opening))
	var size := (.52+.48*opening)*(1.-fall*.72)
	var lean: float = .022*bob+.06*turn+power*[.03,.13,-.06,.06,-.05,.09][payload]
	draw_set_transform(Vector2(0,-stomp*4.),lean+fall*1.8,Vector2(1.+landing*.15,1.-landing*.19)*size)
	# Weight the boots separately from the arms so a cast keeps both soles planted.
	for y in STEP:
		var v := float(y)/GRID
		var upper := 1.-smoothstep(.68,.93,v)
		for x in STEP:
			var u := float(x)/GRID-.5
			var arm := smoothstep(.13,.35,absf(u))*smoothstep(.30,.58,v)*(1.-smoothstep(.74,.9,v))
			var p := Vector2(u,v-.956)*SIZE
			p.y+=upper*(bob*2.1+power*3.)-arm*(power*9.+sin(phase+u*5.)*2.7)
			p.x+=arm*signf(u)*power*4.2
			p.y-=stomp*(1.-upper)*maxf(0.,signf(u)*sin(clock*12.))*8.
			points[y*STEP+x] = p
	RenderingServer.canvas_item_add_triangle_array(get_canvas_item(),faces,points,colors,uv,PackedInt32Array(),PackedFloat32Array(),ART.get_rid())
	draw_set_transform(Vector2.ZERO)
