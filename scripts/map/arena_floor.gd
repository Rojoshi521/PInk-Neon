extends Node2D
## Painted markings in the floor plane, below actors and walkable surfaces.
var arena: String
const AMBER := Color("ffad46")
const ICE := Color("5defff")
const PINK := Color("ff459f")
const WHITE := Color("ccd9ed")
const HUES := [Color("ff394d"), AMBER, Color("50ffa2"), Color("399afe"), Color("c669ff")]
var clock := 0.
var frame := 0


func _process(delta: float) -> void:
	clock += delta
	var tick := int(clock*12.)
	if tick!=frame:
		frame = tick
		queue_redraw()


func _draw() -> void:
	draw_set_transform(Vector2.ZERO,0,Vector2(1,.5))
	match arena:
		"rampage": _yard()
		"prism": _club()
		"rgb01": _pad()


func _stripe(a: Vector2,b: Vector2,c: Color,w: float) -> void:
	draw_line(a,b,Color(c,.13),w+12,true)
	draw_line(a,b,c,w,true)


func _yard() -> void:
	# Recessed octagonal press, with hazard paint and freight lanes.
	for i in 8:
		var normal := Vector2.RIGHT.rotated(i*PI/4)
		var tangent := normal.orthogonal()
		var mid := normal*332
		_stripe(mid-tangent*130,mid+tangent*130,AMBER,6)
		for j in range(-3,4):
			var p := mid+tangent*j*32
			draw_line(p+normal*13,p+normal*45+tangent*15,Color("d48b43"),15,true)
		draw_line(normal*281-tangent*114,normal*281+tangent*114,Color("827e82"),4,true)
	for sign_x in [-1,1]:
		for sign_y in [-1,1]:
			var p := Vector2(172*sign_x,430*sign_y)
			_stripe(p,p+Vector2(0,262*sign_y),Color("d28e49"),6)
			for j in 4:
				var a := p+Vector2(-sign_x*32,sign_y*j*67)
				draw_line(a,a+Vector2(0,32*sign_y),WHITE,5,true)
			# Inward-running brake lights mark the press lane.
			for j in 5:
				var at := Vector2(sign_x*(460+83*j),sign_y*103)
				var tip := at-Vector2(30*sign_x,0)
				var c := AMBER if (j+frame/3)%5==0 else Color("8e5734")
				draw_polyline([at-Vector2(0,45),tip,at+Vector2(0,45)],c,11,true)
	for i in range(-1,2):
		var p := Vector2(i*66,0)
		draw_line(p+Vector2(36,-84),p+Vector2(-36,84),Color("ac7249"),39,true)


func _club() -> void:
	# Inlaid floor LEDs and twin banks of equalizer bars.
	for i in range(-5,6):
		for j in range(-5,6):
			var p := Vector2(i,j)*83
			if p.length() > 428:
				continue
			var c := ICE if (i+j)%2 == 0 else PINK
			draw_rect(Rect2(p-Vector2.ONE*39,Vector2.ONE*78),Color(c,.055))
			draw_rect(Rect2(p-Vector2.ONE*39,Vector2.ONE*78),Color(c,.32),2)
	for i in 24:
		var a := i*PI/12
		var c := PINK if i%6 < 3 else ICE
		draw_arc(Vector2.ZERO,325,a,a+.223,8,Color(c,.22),29,true)
		draw_arc(Vector2.ZERO,325,a,a+.223,8,c,7,true)
	for radius in [96,124,151,174]:
		draw_arc(Vector2.ZERO,radius,0,TAU,80,Color("8765ba"),4,true)
	draw_circle(Vector2.ZERO,67,Color("c53488"))
	draw_circle(Vector2.ZERO,19,Color("100d21"))
	for s in [-1,1]:
		for i in range(-6,7):
			var p := Vector2(s*510,i*38)
			for j in 2+int(5*absf(sin(i*1.25+clock*3.))):
				var at := p+Vector2(s*j*25,0)
				draw_rect(Rect2(at-Vector2(10,13),Vector2(20,26)),ICE.lerp(PINK,j/6.))


func _pad() -> void:
	# Landing target and five segmented navigation light circuits.
	draw_arc(Vector2.ZERO,298,0,TAU,96,Color("acaab4"),14,true)
	for i in 5:
		var start := i*TAU/5
		var end := start+TAU/5-.075
		draw_arc(Vector2.ZERO,342,start,end,23,Color(HUES[i],.18),39,true)
		draw_arc(Vector2.ZERO,342,start,end,23,HUES[i],10,true)
		for j in 8:
			var dir := Vector2.RIGHT.rotated(lerpf(start,end,j/7.))
			draw_line(dir*362,dir*382,HUES[i],6,true)
	for s in [-1,1]:
		draw_line(Vector2(96*s,-158),Vector2(96*s,158),WHITE,51,true)
		for side in [-1,1]:
			for j in 7:
				var at := Vector2(165*side,s*(434+74*j))
				var c: Color = HUES[j%5]
				var active := (frame/2+j)%7==0
				draw_circle(at,20,Color(c,.28 if active else .09))
				draw_circle(at,10,WHITE if active else c.darkened(.38))
		for j in 3:
			var x: float = s*(418+j*55)
			_stripe(Vector2(x,-66),Vector2(x,66),WHITE,12)
	draw_line(Vector2(-96,0),Vector2(96,0),WHITE,50,true)
