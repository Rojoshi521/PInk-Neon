extends "res://scripts/arcade_rig.gd"
## Draw in the concept's 855-wide design space. Feet are the gameplay origin.
const SCALE := .54
const FEET := Vector2(427,426)
const BODY := Vector2(427,282)
const RED := Color("ed263e")
const MID := Color("b81434")
const SHADE := Color("711932")
const RIM := Color("ff308a")
const CORAL := Color("ff756b")
const METAL := Color("805065")
const BLACK := Color("10091b")
const LIGHT := Color("ffd0bc")
const JADE := Color("acbfff")
const CAPS := [Color("4799fe"),Color("ff529c"),Color("ffae10"),Color("ff5599"),Color("3cc5ff"),Color("ffb015"),Color("719aff"),Color("e25afc")]
const PILE := [Vector2(330,187),Vector2(366,168),Vector2(439,188),Vector2(516,175),Vector2(490,197),Vector2(345,203),Vector2(483,208),Vector2(373,219)]
var body_pose := Transform2D.IDENTITY

func _pose(pivot: Vector2, at: Vector2, angle := 0., size := Vector2.ONE) -> Transform2D:
	var pose := Transform2D(angle,size*SCALE,0.,(at-FEET)*SCALE)
	pose.origin -= pose.basis_xform(pivot)
	return pose

func _poly(c: Color, coords: Array, edge := 0.) -> void:
	var pts := PackedVector2Array()
	for i in range(0,coords.size(),2):
		pts.append(Vector2(coords[i],coords[i+1]))
	shape(pts,c,edge)

func _draw() -> void:
	var beat := pulse()
	var walk := action in ["walk","rush"]
	var bob := sin(clock*(12 if walk else 3.4))
	var lift := 5.*bob+(16.*beat if action=="drop" else 0.)
	var center := BODY+Vector2(turn*9,fall*111-lift+(17 if action=="rush" else 0))
	var tilt := .016*bob+.04*turn
	if action=="jam": tilt += .09*sin(clock*27)
	body_pose = _pose(BODY,center,tilt,Vector2(1,1-.55*fall))
	oval(Vector2(0,-3),128-25*fall,13,Color("b5070517"))
	# The rear pair tuck behind the cabinet. Front feet stay planted through idle.
	for side in [-1,1]:
		_leg(side,true,walk,bob)
	var front := (1 if reach.x>=0 else -1) if action=="grab" and reach.y>0 else 0
	for side in [-1,1]:
		if side!=front: _arm(side,center,beat)
	draw_set_transform_matrix(body_pose)
	_globe(beat)
	_cabinet()
	disc(Vector2(311,282),33,METAL,7)
	disc(Vector2(311,282),23,SHADE,6)
	stroke(Vector2(291,283),Vector2(310,282),BLACK,31)
	stroke(Vector2(291,283),Vector2(310,282),METAL,19)
	for side in [-1,1]:
		_leg(side,false,walk,bob)
	if front: _arm(front,center,beat)
	draw_set_transform(Vector2.ZERO)

func _leg(side: int, back: bool, walking: bool, bob: float) -> void:
	var toe := Vector2(330,439) if side<0 else Vector2(607,426)
	if back: toe = Vector2(222,426) if side<0 else Vector2(504,413)
	var step := sin(clock*12+side*1.57+(PI if back else 0.)) if walking else 0.
	toe += Vector2(step*28,-maxf(step,0)*28)
	var size := .91 if back or side>0 else 1.
	var hinge := toe+Vector2(-side*59,-95)*size
	var socket := Vector2(373 if side<0 else 532,340)
	if back: socket = Vector2(321 if side<0 else 460,335)
	draw_set_transform_matrix(_pose(Vector2.ZERO,Vector2.ZERO))
	stroke(socket,hinge,BLACK,59)
	stroke(socket,hinge,SHADE,44)
	disc(socket,28,METAL,6)
	disc(socket,17,BLACK)
	stroke(socket,hinge,SHADE,24)
	draw_set_transform_matrix(_pose(Vector2.ZERO,toe,.026*bob-.18*step,Vector2(-side*size,size*(1.-.54*fall))))
	_poly(SHADE,[-18,-53,-30,-81,-21,-101,-5,-116,21,-122,47,-116,66,-89,52,-64,31,-54,12,0,-9,0],7)
	_poly(RED,[-26,-82,-16,-103,0,-114,23,-118,41,-113,23,-86,-2,-84])
	_poly(RIM,[-26,-81,-22,-100,-6,-114,16,-119,-7,-107])
	_poly(CORAL,[24,-88,41,-113,46,-111,29,-85])
	_poly(METAL,[-28,-54,-20,-79,0,-89,22,-85,38,-61,12,2,-8,2],7)
	_poly(RED,[-25,-52,-16,-77,1,-83,20,-80,31,-63,17,-43,-6,-49,-23,-44])
	_poly(RIM,[-26,-49,-17,-77,-4,-81,-17,-56,-9,-1,-15,-7])
	_poly(SHADE,[19,-80,34,-61,18,-42,8,-47])
	_poly(Color("472037"),[-18,-42,-5,-45,12,-39,-3,-3,-8,-3])
	stroke(Vector2(-19,-44),Vector2(12,-41),BLACK,5)

func _arm(side: int,center: Vector2,beat: float) -> void:
	var left := side<0
	var rest := Vector2(150,242) if left else Vector2(620,231)
	var at := rest+center-BODY+Vector2(side*5*sin(clock*3),9*sin(clock*3+side))
	var grab := action=="grab" and side==(1 if reach.x>=0 else -1)
	if grab: at = at.lerp(FEET+reach/SCALE-Vector2(side*75,100),pulse(.5))
	if action=="snap": at += Vector2(-side*59,80)*beat
	if action in ["jackpot","drop","spill"]: at.y -= 52+beat*26
	if action=="jam": at.y += 95
	at.y += 73*fall
	var joint := center+Vector2(-117 if left else 101,1)
	var elbow := joint.lerp(at,.42)+Vector2(0,12)
	draw_set_transform_matrix(_pose(Vector2.ZERO,Vector2.ZERO))
	disc(joint,33,METAL,8)
	disc(joint,22,SHADE,7)
	stroke(joint,elbow,BLACK,38)
	stroke(joint,elbow,METAL,25)
	stroke(elbow,at,BLACK,52)
	stroke(elbow,at,SHADE,40)
	stroke(elbow-Vector2(0,8),at-Vector2(0,8),METAL,16)
	var rot := side*(.048*sin(clock*3)+.65*fall+(.52 if action=="jam" else 0.))
	var close := beat if action in ["snap","grab","spill"] else .08*sin(clock*4)
	draw_set_transform_matrix(_pose(rest,at,rot-.12*close))
	if left:
		_poly(MID,[107,179,139,209,171,216,187,247,242,214,279,184,283,227,264,258,233,286,177,294,130,251,101,217],7)
		_poly(RED,[155,268,189,243,222,242,248,222,276,200,273,231,233,278,180,288])
		_poly(METAL,[154,215,181,211,199,225,213,202,230,202,248,177,271,179,282,195,257,204,245,231,225,232,212,249,176,248],6)
		_poly(CORAL,[182,240,213,240,223,225,242,225,257,189,277,194,258,206,246,231,225,232,214,248,179,247])
		_poly(RIM,[106,185,118,197,111,217,139,249,127,245,102,218])
	else:
		_poly(MID,[601,234,641,182,675,201,693,261,731,281,705,317,630,300],7)
		_poly(RED,[622,265,658,235,688,271,700,311,634,295])
		_poly(METAL,[646,237,687,233,704,254,724,243,734,267,771,251,752,293,703,316,690,273,670,267],7)
		_poly(LIGHT,[661,249,676,262,694,266,721,246,729,268,764,255,732,274,721,253,696,273,675,269])
	draw_set_transform_matrix(_pose(rest,at,rot+.33*close))
	if left:
		_poly(RED,[143,219,105,158,154,87,227,81,262,106,280,143,200,147,176,210],7)
		_poly(MID,[108,157,164,110,180,151,140,202])
		_poly(RIM,[108,158,155,89,222,84,159,99,114,166])
		_poly(CORAL,[162,98,212,89,252,103,203,99,168,111])
		_poly(METAL,[119,173,161,132,193,106,219,102,263,107,280,144,225,152,211,184,188,185,177,214,135,209],6)
		_poly(SHADE,[180,173,227,125,223,152,209,180,187,181,176,209,151,209])
		_poly(GOLD,[125,174,136,161,136,201])
		_poly(GOLD,[152,146,167,132,167,181,152,197])
		_poly(GOLD,[198,110,214,106,214,135,198,151])
	else:
		_poly(RED,[592,194,617,136,651,115,706,112,752,144,772,189,724,179,664,246,610,238],7)
		_poly(MID,[616,139,633,201,657,215,612,234,596,196])
		_poly(RIM,[593,194,618,137,648,118,702,117,655,124,624,142,599,207])
		_poly(CORAL,[653,124,675,122,733,148,748,156,712,149])
		_poly(METAL,[644,203,665,172,699,154,755,154,779,190,774,232,706,196,685,221],6)
		_poly(GOLD,[652,201,668,176,681,169,665,209])
		_poly(GOLD,[683,216,699,159,716,157,704,192])
		_poly(GOLD,[724,200,735,157,753,158,740,210])
		_poly(CORAL,[745,156,754,157,775,192,764,185])
		stroke(Vector2(673,123),Vector2(724,153),SHADE,4)
	disc(rest,30,METAL,7)
	disc(rest,24,SHADE)
	disc(rest,16,GOLD,6)
	disc(rest-Vector2(2,2),8,Color("ffeb50"))
	draw_arc(rest,26,3.22,5.1,14,RIM,5,true)

func _globe(beat: float) -> void:
	var hub := Vector2(427,199)
	disc(Vector2(428,49),26,GOLD,7)
	disc(Vector2(419,36),6,WHITE)
	_poly(MID,[357,82,363,51,394,41,459,40,493,51,501,86],7)
	_poly(RIM,[363,68,366,54,407,44,386,53,380,66])
	_poly(METAL,[402,46,451,45,462,66,393,65])
	disc(hub,141,Color("393454"),8)
	disc(hub,131,Color("464465"))
	oval(Vector2(429,190),109,97,Color("505179"))
	draw_arc(hub,136,3.15,4.55,32,RIM,9,true)
	draw_arc(hub,136,4.49,6.5,40,JADE,7,true)
	draw_arc(hub,134,4.51,4.94,15,WHITE,5,true)
	stroke(Vector2(334,125),Vector2(362,97),Color("ff9de6"),10)
	draw_arc(hub,118,3.79,4.22,15,Color("ff9de6"),10,true)
	draw_arc(hub,127,5.28,5.68,15,Color("b4b8f7"),6,true)
	var tip := Vector2(436+sin(clock*2.8)*6,111+beat*16)
	stroke(Vector2(435,73),tip,BLACK,21)
	stroke(Vector2(435,76),tip,GOLD,13)
	stroke(Vector2(433,72),Vector2(433,93),WHITE,4)
	for s in [-1,1]:
		var jaw := tip+Vector2(s*(37-10*beat),15)
		var end := jaw+Vector2(-s*13,25)
		for width in [19,12]:
			var c := BLACK if width==19 else Color("dfadad")
			stroke(tip,jaw,c,width)
			stroke(jaw,jaw+Vector2(0,12),c,width)
			stroke(jaw+Vector2(0,12),end,c,width)
	panel(Rect2(tip-Vector2(20,14),Vector2(40,31)),LIGHT,7,5)
	disc(tip,4,METAL)
	for i in PILE.size():
		var p: Vector2 = PILE[i]+Vector2(0,2*sin(clock*3+i)-beat*(12+i))
		var a := -.44 if i%2==0 else .53
		draw_set_transform_matrix(body_pose*Transform2D(a,p))
		disc(Vector2.ZERO,27,Color("e9dae4"),4)
		var cap := PackedVector2Array()
		for j in 17: cap.append(Vector2.RIGHT.rotated(PI+j*PI/16)*26)
		shape(cap,CAPS[i])
		draw_line(Vector2(-26,0),Vector2(26,0),SHADE,3,true)
		draw_arc(Vector2.ZERO,23,3.3,4.7,12,WHITE,3,true)
		oval(Vector2(-8,-14),8,5,WHITE)
	draw_set_transform_matrix(body_pose)
	if damaged:
		draw_polyline([Vector2(495,82),Vector2(487,116),Vector2(508,114),Vector2(483,154)],WHITE,4,true)
	if action=="jam": label("! !",Vector2(403,32),GOLD,45)
	if action=="jackpot":
		panel(Rect2(364,94,128,54),BLACK,9)
		label("7 7 7",Vector2(381,134),WHITE if beat>.6 else GOLD,37)

func _cabinet() -> void:
	_poly(SHADE,[283,212,351,229,497,217,568,220,549,310,500,363,443,369,361,362,310,321],8)
	_poly(RED,[294,224,357,241,554,229,533,308,490,343,361,344,323,299])
	_poly(MID,[301,233,348,241,376,338,322,308])
	_poly(CORAL,[345,236,353,239,369,284,361,282])
	_poly(LIGHT,[284,213,352,230,492,217,565,221,560,235,499,232,352,245,290,227],5)
	_poly(BLACK,[323,272,379,281,404,258,417,273,428,241,499,239,514,266,528,251,543,272,558,250,545,292,527,267,514,286,499,263,482,282,466,265,448,283,432,266,417,289,402,268,383,289,332,280])
	_poly(METAL,[413,365,422,305,434,294,499,294,505,302,495,360,478,365],6)
	_poly(SHADE,[420,351,495,348,493,357,419,362])
	panel(Rect2(471,298,25,48),LIGHT,4)
	panel(Rect2(477,304,13,36),BLACK,3)
	disc(Vector2(448,324),20,GOLD,5)
	disc(Vector2(448,324),14,Color("ffe453"))
	stroke(Vector2(449,314),Vector2(447,334),Color("e47c18"),6)
	disc(Vector2(439,314),4,WHITE)
	# Keep the face turned slightly toward the viewer, like the three-quarter reference.
	for s in [-1,1]:
		var eye := Vector2(466+s*48+turn*19,221)
		draw_set_transform_matrix(body_pose*Transform2D(0,Vector2(s,1),0,eye))
		panel(Rect2(-27,-26,55,56),WHITE,23,6)
		stroke(Vector2(-3,-9),Vector2(-3,10),BLACK,10)
		_poly(MID,[-25,-19,18,-43,28,-23,-24,0],7)
		_poly(RED,[-20,-15,17,-36,20,-28,-20,-8])
		_poly(RIM,[3,-26,17,-37,20,-31,7,-22])
	draw_set_transform_matrix(body_pose)
