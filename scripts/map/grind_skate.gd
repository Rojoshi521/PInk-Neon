extends Node2D
## Lives behind the rider in player space so the skate and sparks share the
## character's interpolation, including at low render frame rates.
const SKATE = preload("res://art/terrain/grind_skate.svg")
const Rail = preload("res://scripts/map/grind_rail.gd")
var direction := Vector2.ZERO
var clock := 0.


func _ready():
	var mat := CanvasItemMaterial.new()
	mat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	material = mat
	hide()


func follow(feet: Vector2, heading: Vector2, delta: float):
	if heading==Vector2.ZERO:
		hide()
		clock = 0.
		return
	direction = heading
	position = feet
	if not visible: reset_physics_interpolation()
	show()
	clock += delta
	queue_redraw()


func _draw():
	var contact := Vector2.DOWN*20.
	var normal := direction.orthogonal()
	var tail := contact-direction*42.
	for i in 4:
		var start := tail-direction*i*43.
		draw_line(start,start-direction*48.,Color(Rail.PINK,.8-i*.19),13.-i*3.,true)
	for i in 16:
		var t := fposmod(clock*3.4+i*.38197,1.)
		var at := tail-direction*t*(130.+55.*sin(i*8.7))+normal*sin(i*2.4)*t*64.
		at.y += t*(98.*t-92.)
		var tint := Color(Color("ffcd54") if i%3 else Color.WHITE,1.-t*t)
		var streak := direction*(9.+22.*(1.-t))
		draw_line(at,at-streak,Color(Rail.PINK,.48*(1.-t)),8,true)
		draw_line(at,at-streak,tint,3.5,true)
	draw_circle(tail,12.+sin(clock*45.)*4.,Color("fff1bc"))
	# Keep the platform upright when travelling left and on steep rails.
	var deck := Vector2(direction.x,direction.y*.52).normalized()
	var down := deck.orthogonal()
	if down.y<0.: down = -down
	draw_set_transform_matrix(Transform2D(deck,down,Vector2.ZERO))
	draw_texture_rect(SKATE,Rect2(-74,-13,148,46),false)
