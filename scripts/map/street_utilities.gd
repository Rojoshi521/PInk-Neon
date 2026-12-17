extends RefCounted
## All pivots are at street level. The fan turns in the pavement plane,
## while air streaks and the first few pixels of lid travel rise vertically.
const FRAME = preload("res://art/terrain/manhole_frame.svg")
const COVER = preload("res://art/terrain/manhole_cover.svg")
const VENT = preload("res://art/terrain/air_vent.svg")
const ROTOR = preload("res://art/terrain/vent_rotor.svg")
const CYAN := Color("6bfaff")
const AMBER := Color("ff9336")
const FLOOR := Vector2(1,.5)


static func manhole(c: Node2D, p: Vector2, time: float, age: float):
	var lift := smoothstep(0.,.12,age)-smoothstep(.78,.91,age)
	var slide := smoothstep(.06,.27,age)-smoothstep(.58,.83,age)
	c.draw_texture_rect(FRAME,Rect2(p-Vector2(120,62),Vector2(240,124)),false)
	c.draw_set_transform(p,0,FLOOR)
	for i in 8:
		var start := i*TAU/8.-.29
		var glow := .5+.5*cos(3*time-i*PI/2)
		c.draw_arc(Vector2.ZERO,92,start,start+.58,12,Color(AMBER,.13+.18*glow+.3*lift),16,true)
		c.draw_arc(Vector2.ZERO,92,start,start+.58,12,AMBER.lerp(Color("fff8a3"),maxf(lift,glow*.72)),7,true)
	c.draw_set_transform(Vector2.ZERO)
	var offset := Vector2(-59,-29.5)*slide
	if lift>0.:
		c.draw_set_transform(p+offset,0,FLOOR)
		c.draw_circle(Vector2.ZERO,86,Color("070916",lift*.58))
		c.draw_set_transform(Vector2.ZERO)
	c.draw_texture_rect(COVER,Rect2(p+offset-Vector2(84,46+lift*11),Vector2(168,93)),false)


static func vent(c: Node2D, p: Vector2, time: float, age: float):
	c.draw_texture_rect(VENT,Rect2(p-Vector2(140,70),Vector2(280,150)),false)
	# The extra rotation decelerates through exactly two blade spacings.
	var boost := 1.-clampf(age/.72,0.,1.)
	var angle := time*2.45-boost*boost*TAU/3.
	var plane := Transform2D(Vector2.RIGHT,Vector2(0,.5),p)
	c.draw_set_transform_matrix(plane*Transform2D(angle,Vector2.ZERO))
	c.draw_texture_rect(ROTOR,Rect2(-80,-80,160,160),false)
	c.draw_set_transform_matrix(plane)
	for i in [-2,-1,1,2]:
		var x: float = i*30.
		var span := sqrt(85.*85.-x*x)
		c.draw_line(Vector2(x,-span),Vector2(x,span),Color("080e20"),8,true)
		c.draw_line(Vector2(x-1,-span),Vector2(x-1,span),Color("596880"),3,true)
	c.draw_circle(Vector2.ZERO,83,Color(CYAN,.14+.56*boost),false,10,true)
	c.draw_set_transform(Vector2.ZERO)
	# Narrow streams leave the centre clear enough to see the spinning blades.
	for i in 10:
		var f := fposmod(time*1.24+i*.37,1.)
		var x := (42.+i%5*8.)*(-1. if i%2 else 1.)
		var base := p+Vector2(x,cos(i*3.7)*19.-f*83.)
		c.draw_line(base,base+Vector2.UP*(13+16*f),Color(CYAN,sin(PI*f)*.73),3,true)
	for i in 2:
		var f := fposmod(time*1.15+i*.5,1.)
		var tip := p-Vector2(0,33+f*87)
		var arrow := PackedVector2Array([tip+Vector2(-21,10),tip,tip+Vector2(21,10)])
		c.draw_polyline(arrow,Color(CYAN,.2*sin(PI*f)),12,true)
		c.draw_polyline(arrow,Color("bcffff",.94*sin(PI*f)),5,true)


static func launch(c: Node2D, p: Vector2, age: float):
	for i in 18:
		var f := clampf((age-.035*(i%5))/.37,0.,1.)
		var u := Vector2.from_angle(TAU*i/18.)*FLOOR
		var base := p+u*(57+f*34)-Vector2(0,f*188)
		var end := base+u*8-Vector2(0,54+23*sin(i*3.))
		c.draw_line(base,end,Color(CYAN,.24*sin(PI*f)),11,true)
		c.draw_line(base,end,Color("d7ffff",sin(PI*f)),3,true)
