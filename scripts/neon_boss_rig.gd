extends "res://scripts/arcade_rig.gd"
const LIME := Color("caff26")
const STEEL := Color("86849c")
const DARK := Color("33223f")
const ORANGE := Color("ff7734")
const FLAVORS := [Color("ff4466"),ORANGE,Color("4eafff"),Color("b36bff"),Color("61e784"),PINK]
const SYMBOLS := ["★","»","◆","◎","+","♥"]
var tint := AQUA
var payload := 0
var vending := 0.
var prone := 0.
var hidden_depth := 0.

func _process(dt: float) -> void:
	super._process(dt)
	vending = maxf(vending-dt,0.)

func poly(coords: Array, c: Color, edge := 0.) -> void:
	var a := PackedVector2Array()
	for i in range(0,coords.size(),2): a.append(Vector2(coords[i],coords[i+1]))
	shape(a,c,edge)

func bez(a: Vector2,b: Vector2,c: Vector2,d: Vector2,w: float,col: Color) -> void:
	var line := PackedVector2Array()
	for i in 17: line.append(a.bezier_interpolate(b,c,d,i/16.))
	draw_polyline(line,col,w,true)

func tube(a: Vector2,b: Vector2,w: float,col: Color) -> void:
	stroke(a,b,INK,w+8)
	stroke(a,b,col,w)
	stroke(a+Vector2(0,-w*.25),b+Vector2(0,-w*.25),col.lightened(.36),w*.22)

func stud(p: Vector2,r: float,col: Color) -> void:
	disc(p,r,col.darkened(.4),4)
	disc(p-Vector2(0,r*.13),r*.79,col)
	disc(p-Vector2(r*.28,r*.39),r*.21,WHITE)

func glare(p: Vector2,s: int,col: Color) -> void:
	var a := p+Vector2(-s*13,-4)
	var b := p+Vector2(s*17,-19)
	oval(p,15,17,col,4)
	oval(p-Vector2(s*4,0),5,11,INK)
	stroke(a,b,INK,10)

func can(p: Vector2,c: Color,k: float) -> void:
	panel(Rect2(p-Vector2(18,25)*k,Vector2(36,50)*k),c,8*k,3*k)
	stroke(p+Vector2(-12,17)*k,p+Vector2(-12,-17)*k,c.lightened(.36),4*k)
	for y in [-22,22]: stroke(p+Vector2(-13,y)*k,p+Vector2(13,y)*k,WHITE,4*k)
	bez(p+Vector2(-15,6)*k,p+Vector2(6,7)*k,p+Vector2(-8,-7)*k,p+Vector2(15,-7)*k,5*k,WHITE)
