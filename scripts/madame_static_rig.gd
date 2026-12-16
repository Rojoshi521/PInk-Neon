extends "res://scripts/arcade_rig.gd"
## Authoring space is the 770px concept sheet. The cable tips straddle the floor.
const SCALE := .71
const FEET := Vector2(406,437)
const WAIST := Vector2(424,265)
const HEAD := Vector2(413,144)
const DARK := Color("10081b")
const PLUM := Color("351241")
const VIOLET := Color("692379")
const ROSE := Color("ff52df")
const LILAC := Color("efa3ef")
const LIGHT_SKIN := Color("ffdacb")
const SILK := Color("ffe5f4")
const SHADOW := Color("cf95b5")
const CYAN := Color("29f6fa")
const SCREEN := Color("142441")
# Two cubic segments per cable, from beneath the skirt to the plug collar.
const CABLES := [
	[354,274,344,332,304,326,282,309,254,291,232,308,223,330],
	[376,283,363,358,341,361,305,355,277,351,262,369,257,386],
	[400,291,401,363,401,379,365,383,344,385,337,396,333,416],
	[428,299,423,356,425,390,451,397,467,403,475,409,480,431],
	[454,292,452,369,474,386,514,375,541,367,556,375,564,391],
	[469,282,486,355,520,358,541,329,551,316,559,310,574,312]
]
var duplicate_screen := false

func _pose(pivot: Vector2, at: Vector2, angle := 0., size := Vector2.ONE) -> Transform2D:
	var pose := Transform2D(angle,size*SCALE,0.,(at-FEET)*SCALE)
	pose.origin -= pose.basis_xform(pivot)
	return pose

# Quadratic contours keep the flared collar and curved glass smooth at close range.
func _curve(c: Color, points: Array, edge := 0.) -> void:
	var a := Vector2(points[0],points[1])
	var path := PackedVector2Array([a])
	for i in range(2,points.size(),4):
		var b := Vector2(points[i],points[i+1])
		var end := Vector2(points[i+2],points[i+3])
		for j in range(1,7):
			var t := j/6.
			path.append(a.lerp(b,t).lerp(b.lerp(end,t),t))
		a = end
	if path[0]==path[-1]: path.resize(path.size()-1)
	var colors := PackedColorArray()
	for p in path:
		var light := clampf((p.y-path[0].y)/120.,-.2,.2)
		colors.append(c.darkened(light) if light>0. else c.lightened(-light))
	draw_polygon(path,colors)
	if edge>0:
		path.append(path[0])
		draw_polyline(path,DARK,edge,true)

func _draw() -> void:
	var beat := pulse(.5)
	var sway := sin(clock*3.)
	var high := action in ["channel","signal"]
	var body := WAIST+Vector2(turn*12,9*sway+118*fall-24*beat)
	if action=="mute": body += Vector2(8*sin(clock*42),44)
	var tilt := .075*turn+.032*sway
	var pose := _pose(WAIST,body,tilt,Vector2(1,1-.55*fall))
	if not duplicate_screen:
		oval(Vector2.ZERO,114+4*sway,14,Color("81070514"))
		for i in 6: _cable(i,pose,beat,high)
		for s in [-1,1]: _arm(s,pose,beat,high)
		draw_set_transform_matrix(pose)
		_costume(beat)
	var at := body+(HEAD-WAIST)+Vector2(turn*12,fall*75)
	if duplicate_screen: at = FEET+Vector2(0,-188+10*sway)
	var angle := -tilt+.12*beat+.45*fall
	if action=="dead_air": angle += sin(clock*9)*.1
	var face := _pose(HEAD,at,angle,Vector2(1,1-.5*fall))
	draw_set_transform_matrix(face)
	_television(beat,face)
	draw_set_transform(Vector2.ZERO)

func _cable(i: int, pose: Transform2D, beat: float, high: bool) -> void:
	var data: Array = CABLES[i]
	var s := -1 if i<3 else 1
	var path := PackedVector2Array()
	var shine := PackedVector2Array()
	var wave := sin(clock*2.8+i*1.9)-sin(i*1.9)
	var motion := Vector2(s*6*wave,10*wave)
	if action=="walk": motion += Vector2(-turn*32,sin(clock*9+i)*14)
	if high: motion.y -= absf(i-2.5)*(23+beat*18)
	if action=="whip" and i in [0,5]: motion += Vector2(s*22,154)*beat
	motion.y += (405.-data[13])*fall
	var root_pos := pose*Vector2(data[0],data[1])/SCALE+FEET
	var shift := root_pos-Vector2(data[0],data[1])
	for part in 2:
		var k := part*6
		var a := Vector2(data[k],data[k+1])
		var b := Vector2(data[k+2],data[k+3])
		var c := Vector2(data[k+4],data[k+5])
		var d := Vector2(data[k+6],data[k+7])
		for j in range(0 if part==0 else 1,15):
			var f := (part+j/14.)*.5
			var p := a.bezier_interpolate(b,c,d,j/14.)
			p += shift.lerp(motion,f)+Vector2(wave*6,9*sin(clock*4+i+f*TAU))*sin(f*PI)
			path.append(p)
	draw_set_transform_matrix(_pose(Vector2.ZERO,Vector2.ZERO))
	for j in path.size():
		var tangent := (path[mini(j+1,28)]-path[maxi(0,j-1)]).normalized()
		shine.append(path[j]+tangent.orthogonal()*s*9.)
	draw_polyline(path,DARK,32,true)
	draw_polyline(path,PLUM,24,true)
	draw_polyline(path,VIOLET,18,true)
	draw_polyline(shine,ROSE,4,true)
	var tip := path[28]
	var dir := (tip-path[26]).normalized()
	draw_set_transform_matrix(_pose(Vector2.ZERO,tip,dir.angle()))
	stroke(Vector2(0,0),Vector2(41,0),DARK,16)
	stroke(Vector2(0,0),Vector2(41,0),SHADOW,10)
	stroke(Vector2(0,-2),Vector2(39,-2),SILK,6)
	draw_line(Vector2(29,-6),Vector2(29,6),DARK,4,true)
	_curve(Color("0db8c6"),[-12,-15,-3,-18,10,-12,7,0,10,14,-2,11,-12,15,-15,1,-12,-15],4)
	_curve(CYAN,[-10,-12,-2,-14,7,-11,5,-7,6,0,-2,-2,-11,0])
	stroke(Vector2(-8,-9),Vector2(4,-8),WHITE,2)

func _arm(s: int,pose: Transform2D,beat: float,high: bool) -> void:
	var elbow := Vector2(318,252) if s<0 else Vector2(499,242)
	var shoulder := Vector2(389,214) if s<0 else Vector2(443,214)
	var wave := sin(clock*3.5+s)-sin(s)
	elbow.y += wave*6+fall*35
	var angle := .015+wave*.06 if s<0 else -.22+wave*.06
	if high:
		elbow.y -= 36+beat*24
		angle -= .48
	elif action=="whip":
		angle += .72*beat
		elbow.x += s*27*beat
	elif action=="scan": angle += s*beat*.45
	elif action=="dead_air": angle -= beat*.36
	elif action=="pattern": angle += .4*sin(clock*9+s)
	elif action=="mute": angle += 1.26
	angle += fall*1.5
	draw_set_transform_matrix(pose)
	stroke(shoulder,elbow,DARK,32)
	stroke(shoulder,elbow,VIOLET,23)
	var band := shoulder.lerp(elbow,.65)
	draw_set_transform_matrix(pose*Transform2D((elbow-shoulder).angle(),band))
	draw_rect(Rect2(-11,-13,22,26),DARK)
	draw_rect(Rect2(-7,-11,14,22),LIGHT_SKIN)
	draw_rect(Rect2(-7,-11,14,6),SHADOW)
	draw_set_transform_matrix(pose*Transform2D(angle*s,Vector2(s,1),0.,elbow))
	_curve(SILK,[-4,-18,10,-17,42,-37,48,-30,53,-22,24,9,12,21,-4,14,-4,-18],6)
	_curve(SHADOW,[1,-14,2,1,14,13,27,0,47,-24,32,-1,12,17,1,10,1,-14])
	# One continuous outline around four splayed glove fingers.
	var palm := Vector2(57,-33)
	var fingers := [[Vector2(46,-48),Vector2(51,-62)],[Vector2(82,-48),Vector2(106,-43)],[Vector2(87,-36),Vector2(110,-23)],[Vector2(81,-26),Vector2(89,-11)]]
	for edge in [true,false]:
		var color := DARK if edge else SILK
		var width := 16. if edge else 8.
		disc(palm,19 if edge else 14,color)
		for finger in fingers:
			var path := PackedVector2Array([palm])
			for j in range(1,7):
				var t := j/6.
				path.append(palm.lerp(finger[0],t).lerp(finger[0].lerp(finger[1],t),t))
			draw_polyline(path,color,width,true)
			disc(path[-1],width*.5,color)
	stroke(Vector2(37,-25),palm,SILK,16)
	if high: disc(palm-Vector2(0,39),6+beat*9,CYAN,3)

func _costume(beat: float) -> void:
	_curve(PLUM,[365,190,422,180,482,202,450,230,437,268,452,289,426,320,401,297,407,259,392,221,365,190],6)
	_curve(VIOLET,[394,206,424,200,459,218,439,237,423,263,413,228,394,206])
	_curve(SILK,[389,295,412,278,425,260,449,281,458,304,444,322,427,337,406,324,389,295],6)
	_poly_diamond(Vector2(426,291),24,27,VIOLET)
	_curve(SILK,[422,267,380,244,328,285,354,300,383,318,405,300,422,267],6)
	_curve(VIOLET,[411,268,382,250,348,277,368,293,382,299,403,280,411,268])
	_curve(LILAC,[350,277,370,258,394,262,372,263,350,277])
	_curve(SILK,[428,264,469,257,492,299,476,308,462,318,443,298,428,264],6)
	_curve(VIOLET,[436,266,458,260,481,289,470,296,462,300,447,282,436,266])
	_curve(ROSE,[442,265,466,268,481,289,459,271,442,265])
	# Folded opera collar.
	_curve(SILK,[420,267,394,212,320,221,323,212,332,207,311,196,279,191,305,171,356,171,409,196,420,267],5)
	_curve(ROSE,[288,190,337,179,386,217,350,202,323,207,309,199,288,190])
	_curve(LILAC,[325,217,373,211,412,250,372,205,325,217])
	_curve(SILK,[427,266,445,178,498,177,516,181,524,193,498,196,485,207,493,214,493,219,454,219,427,266],5)
	_curve(ROSE,[452,214,475,182,515,191,485,192,452,214])
	_poly_diamond(Vector2(425,228),15+beat*3,20,DARK)
	_poly_diamond(Vector2(425,228),11+beat*3,15,ROSE)
	_poly_diamond(Vector2(425,227),6,8,WHITE)
	_poly_diamond(WAIST,12,15,DARK)
	_poly_diamond(WAIST,8,10,SHADOW)
	_poly_diamond(WAIST,4,5,WHITE)

func _poly_diamond(p: Vector2,x: float,y: float,c: Color) -> void:
	shape([p+Vector2(0,-y),p+Vector2(x,0),p+Vector2(0,y),p-Vector2(x,0)],c)

func _television(beat: float,face: Transform2D) -> void:
	for s in [-1,1]:
		var start := Vector2(410+s*15,79)
		var end := Vector2(354,35) if s<0 else Vector2(471,41)
		end += Vector2(s*beat*19,5*sin(clock*4+s)-5*sin(s))
		var line := PackedVector2Array()
		for i in 15:
			line.append(start.bezier_interpolate(start+Vector2(s*4,-33),end+Vector2(-s*17,-4),end,i/14.))
		draw_polyline(line,DARK,13,true)
		draw_polyline(line,SHADOW,7,true)
		draw_polyline(line,SILK,4,true)
		disc(end,11,Color("05cedd"),5)
		disc(end-Vector2(0,2),8,CYAN)
		disc(end+Vector2(2,-4),4,WHITE)
	oval(Vector2(422,83),23,12,ROSE,5)
	oval(Vector2(416,77),12,4,LILAC)
	_curve(PLUM,[367,78,341,88,323,104,318,140,335,178,359,188,383,191,382,112,367,78],6)
	_curve(ROSE,[327,105,346,89,363,83,348,95,329,108,329,121,323,130])
	_curve(VIOLET,[376,78,425,77,488,98,506,102,503,127,500,163,486,193,482,205,466,203,414,199,373,190,358,188,356,167,349,122,355,94,358,79,376,78],6)
	_curve(LILAC,[375,82,356,84,360,114,358,154,368,181,348,168,357,95,358,80,375,82])
	_curve(PLUM,[374,83,426,80,488,104,505,111,488,159,497,112,479,111,420,96,374,83])
	oval(Vector2(336,145),25,29,VIOLET,6)
	oval(Vector2(331,145),22,27,ROSE,4)
	oval(Vector2(330,145),14,19,DARK,3)
	oval(Vector2(330,145),7,10,Color("e013ae"))
	oval(Vector2(330,142),4,6,ROSE)
	_curve(SCREEN,[380,93,430,94,482,111,494,114,489,134,485,162,475,182,473,191,460,188,420,181,383,177,374,177,373,163,369,128,372,103,372,94,380,93],5)
	draw_polyline([Vector2(387,93),Vector2(431,98),Vector2(479,109),Vector2(489,114),Vector2(491,122)],SILK,3,true)
	draw_polyline([Vector2(380,177),Vector2(423,182),Vector2(466,190),Vector2(474,187)],Color("978acc"),3,true)
	draw_set_transform_matrix(face*Transform2D(.15,Vector2(430,142)))
	for i in 10:
		var y := i*7-31
		var w := 50.-absf(y)*.16
		draw_line(Vector2(-w,y),Vector2(w,y),Color("263a5b"),4,true)
	var hue := PINK if damaged or action=="signal" else CYAN
	if action=="mute" or action=="defeat":
		for i in 10:
			var p := Vector2(22*sin(clock*27+i*12),i*6-27)
			stroke(p-Vector2(19,0),p+Vector2(19,0),WHITE if i%2 else hue,4)
		return
	draw_set_transform_matrix(face*Transform2D(.15,Vector2(430+turn*4,142)))
	for s in [-1,1]:
		var eye := Vector2(s*31,-11)
		var a := eye+Vector2(-s*12,6)
		var b := eye+Vector2(s*12,-7)
		stroke(a,b,Color(hue,.18),16)
		draw_line(a,b,hue,9,true)
		draw_line(eye,eye+Vector2(0,13),hue,7,true)
		stroke(eye+Vector2(s*5,-8),eye+Vector2(s*5,-1),hue,5)
		stroke(eye+Vector2(s*7,17),eye+Vector2(s*11,17),Color(hue,.65),4)
	if duplicate_screen:
		for i in 3: stroke(Vector2(i*15-18,15),Vector2(i*15-11,15),hue,5)
	else:
		_curve(hue,[-10,8,4,9,20,10,15,27,5,34+beat*4,-6,30,-10,8])
	if action=="scan":
		stroke(Vector2(-44,-26+beat*51),Vector2(44,-26+beat*51),WHITE,3)
	if action=="pattern":
		for i in 8:
			draw_rect(Rect2(-43+i*11,-29,9,10+beat*34),[WHITE,CYAN,PINK,VIOLET][i%4])
	if action=="signal":
		for s in [-1,1]:
			for j in 3:
				var r := 20.+fmod(clock*53+j*14,42)
				var a := PI if s<0 else 0.
				draw_arc(Vector2(73*s,-27),r,a-.62,a+.62,15,Color(CYAN,1.-(r-20.)/42.),4,true)
