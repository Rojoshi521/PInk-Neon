extends AnimatedSprite2D
## Art coordinates are relative to the feet. ArenaBoss drives this clock during combat.
const INK := Color("130d22")
const WHITE := Color("fff3db")
const GOLD := Color("ffbd38")
const AQUA := Color("59fff2")
const PINK := Color("ff479d")
var facing := "s"
var action := "idle"
var elapsed := 0.
var clock := 0.
var duration := 0.
var cue := 0.
var fall := 0.
var turn := 0.
var damaged := false
var reach := Vector2.ZERO

func play_action(move: String, direction: String) -> void:
	action = move
	facing = direction
	elapsed = 0.
	duration = 0.
	cue = 0.
	reach = Vector2.ZERO
	queue_redraw()

func _process(dt: float) -> void:
	clock += dt
	elapsed += dt
	if duration > 0 and elapsed >= duration:
		play_action("idle",facing)
	turn = move_toward(turn, -1. if facing.contains("w") else (1. if facing.contains("e") else 0.),dt*8)
	fall = smoothstep(.05,.82,elapsed) if action == "defeat" else 0.
	queue_redraw()

func pulse(width := .34) -> float:
	if cue <= 0: return 0.
	return smoothstep(cue-width,cue,elapsed)*(1.-smoothstep(cue,cue+width,elapsed))

func oval(p: Vector2, rx: float, ry: float, c: Color, edge := 0.) -> void:
	var pts := PackedVector2Array()
	for i in 32: pts.append(p+Vector2.RIGHT.rotated(i*TAU/32)*Vector2(rx,ry))
	shape(pts,c,edge)

func shape(pts: PackedVector2Array,c: Color,edge := 0.) -> void:
	draw_colored_polygon(pts,c)
	if edge > 0:
		pts.append(pts[0])
		draw_polyline(pts,INK,edge,true)

func stroke(a: Vector2,b: Vector2,c: Color,w: float) -> void:
	draw_line(a,b,c,w,true)
	draw_circle(a,w*.5,c,true,-1,true)
	draw_circle(b,w*.5,c,true,-1,true)

func disc(p: Vector2,r: float,c: Color,edge := 0.) -> void:
	if edge: draw_circle(p,r+edge*.5,INK,true,-1,true)
	draw_circle(p,r,c,true,-1,true)

func panel(r: Rect2,c: Color,radius: float,edge := 0.) -> void:
	var box := StyleBoxFlat.new()
	box.bg_color = c
	box.set_corner_radius_all(roundi(radius))
	box.anti_aliasing = true
	box.border_color = INK
	box.set_border_width_all(roundi(edge))
	draw_style_box(box,r)

func label(s: String,pos: Vector2,c: Color,size: int) -> void:
	draw_string(ThemeDB.fallback_font,pos,s,HORIZONTAL_ALIGNMENT_LEFT,-1,size,c)
