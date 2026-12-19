extends Node2D
## Midnight Metro. All coordinates are in the original 1672x941 illustration.
const CAR = preload("res://art/ui/metro/car.png")
const CITY = preload("res://art/ui/metro/city.png")
var board := ShaderMaterial.new()
var riders: Array[Polygon2D] = []
var bee: Polygon2D
var claw: Polygon2D
var clock := 0.0
var lights := Node2D.new()


# Rigid articulated sprites with local pivots. UVs stay in carriage space.
func _piece(pivot: Vector2, outline: Array, tex: Texture2D = CAR) -> Polygon2D:
	var poly := Polygon2D.new()
	var points := PackedVector2Array()
	for i in range(0, outline.size(), 2):
		points.append(Vector2(outline[i], outline[i+1]))
	poly.texture = tex
	poly.uv = points
	poly.polygon = points
	poly.offset = -pivot
	poly.position = pivot
	add_child(poly)
	return poly


func _ready() -> void:
	var car := Sprite2D.new()
	car.centered = false
	car.texture = CAR
	board.shader = preload("res://scripts/metro_board.gdshader")
	car.material = board
	add_child(car)
	var sky := ShaderMaterial.new()
	sky.shader = preload("res://scripts/metro_city.gdshader")
	sky.set_shader_parameter("legend",Run.mastery.legend)
	# Window openings follow the hanging grips, frame and passengers' shoulders.
	_piece(Vector2.ZERO, [
		87,274,97,254,109,249,113,262,156,262,162,254,161,247,218,247,218,255,225,262,264,262,
		270,256,269,247,356,247,356,255,362,262,402,262,408,255,407,247,508,247,507,255,513,262,
		554,262,560,256,559,247,648,247,648,255,654,262,694,262,700,255,699,247,728,247,748,263,
		748,456,734,478,699,480,647,474,605,454,589,456,600,482,562,482,550,465,
		481,464,452,481,405,481,344,474,312,484,273,484,256,478,188,476,123,481,99,475,87,459
	], CITY).material = sky
	_piece(Vector2.ZERO, [
		779,267,793,250,811,248,812,255,818,262,858,262,864,255,863,247,943,247,943,255,
		949,262,990,262,996,255,995,247,1027,247,1041,257,1051,274,1051,430,1012,478,949,480,930,468,907,473,897,484,800,481,779,462
	], CITY).material = sky
	_piece(Vector2.ZERO, [1062,263,1106,263,1106,460,1096,477,1062,481], CITY).material = sky
	# Swarm and the scout drone.
	riders.append(_piece(Vector2(181,481), [
		89,463,88,446,111,418,101,389,111,368,145,349,175,348,194,361,222,360,249,371,
		266,394,265,410,244,434,231,439,231,473,208,491,183,495,138,480,108,477]))
	bee = _piece(Vector2(258,461),[236,448,241,440,251,441,256,436,272,443,278,460,272,475,257,478,242,470])
	# Snapshot, Gunslinger, Ronin.
	riders.append(_piece(Vector2(361,491), [
		294,475,285,452,290,433,285,418,311,427,300,411,296,392,316,401,339,374,365,368,
		383,388,400,387,420,405,421,432,412,448,411,473,391,499,362,505,334,489,311,496]))
	riders.append(_piece(Vector2(501,486), [
		435,480,450,467,433,470,445,451,426,438,445,439,435,415,437,390,449,402,471,395,
		490,373,512,371,501,383,535,379,554,390,568,413,563,434,553,441,553,464,533,490,490,497,464,476]))
	riders.append(_piece(Vector2(669,489), [
		589,437,602,420,583,417,602,400,583,395,603,377,640,375,633,363,663,373,676,388,
		701,389,726,410,721,448,710,437,707,476,690,495,647,495,632,473,609,473,605,451,615,430]))
	# Hotwire's left actuator and right wrist are separate from the head.
	_piece(Vector2.ZERO,[738,475,735,414,749,387,751,365,776,340,798,345,810,362,803,379,780,385,769,424,785,457,799,487,772,493])
	claw = _piece(Vector2(919,466),[891,399,893,379,902,368,925,362,955,390,957,419,934,473,913,488,901,472,923,421,897,415])
	riders.append(_piece(Vector2(838,483), [
		776,458,783,427,801,412,783,400,809,398,792,380,827,389,817,368,853,380,875,373,
		889,399,901,428,889,452,887,476,863,495,822,497,796,482]))
	# Highscore.
	riders.append(_piece(Vector2(1023,493), [
		946,478,954,449,979,419,968,396,986,380,1010,390,1033,394,1050,376,1073,384,
		1066,412,1080,446,1097,436,1085,462,1097,454,1080,475,1060,480,1048,505,995,508,972,494]))
	lights.draw.connect(_draw_lights)
	add_child(lights)


func _process(delta: float) -> void:
	clock += delta
	var t := clock
	var beat := t * TAU * 140.0 / 60.0
	var sway := .014*sin(2.8*t) + .004*sin(7.3*t)
	bee.position = Vector2(258+9*sin(t*2.1),443+13*cos(t*3.8)+2*sin(t*19))
	bee.rotation = .21*sin(t*6)
	riders[0].rotation = sway-.049*cos(t*3.8)
	riders[1].rotation = sway+.08*pow(.5+.5*sin(t*1.7),4)
	riders[2].rotation = sway+.046*sin(beat*.5)
	riders[3].rotation = sway*.55+.025*sin(t*1.35)
	riders[4].rotation = sway-.045*sin(t*2.15)
	claw.rotation = .108*sin(t*2.15)+.035*sin(t*7)
	riders[5].rotation = sway+.055*sin(beat*.25)+.02*sin(beat)
	lights.queue_redraw()


func _draw_lights() -> void:
	var t := clock
	if Run.mastery.legend:
		for i in 6:
			var spot := Vector2(riders[i].position.x,438)
			for j in 8:
				var u := fposmod(t*.32+i*.49+j*.123,1.)
				var p := spot+Vector2(sin(t*.83+j*9.+i)*81.,-u*178.)
				var ink := Color.from_hsv(fposmod(t*.2+i*.17,1.),.56,1.,sin(PI*u))
				lights.draw_line(p-Vector2(5,0),p+Vector2(5,0),ink,2.)
				lights.draw_line(p-Vector2(0,7),p+Vector2(0,7),ink,2.)
	var beat := t*TAU*140.0/60.0
	var pulse := .5+.5*cos(beat)
	# Camera focus lamp and lens glint.
	var focus := pow(maxf(0,sin(t*1.7)),16)
	lights.draw_circle(Vector2(393,530),3,Color(1,.83,.48,focus))
	lights.draw_circle(Vector2(392,545),8,Color(1,.37,.75,focus*.6))
	# Mini equalizer and scanning eyepiece follow the moving heads.
	for i in 4:
		var h := 3+roundf(6*(.5+.5*sin(beat*2+i*2)))
		var pos := riders[2].transform * Vector2(-27+i*3,-16)
		lights.draw_rect(Rect2(pos.x,pos.y-h,2,h),Color("ff99dd"))
	var lens := riders[3].transform * Vector2(17,-32)
	var scan := fmod(t*.4,1.0)
	if scan < .4:
		lights.draw_line(lens+Vector2(scan*56-11,-8),lens+Vector2(scan*56-11,8),Color("cbff85"),2)
	# Servo status light and the changing glow from the handheld.
	lights.draw_circle(claw.transform*Vector2(-15,-70),7,Color(1,.68,.2,pulse*.72))
	lights.draw_circle(Vector2(1030,518),29,Color(.76,.2,1,.06+.11*pulse))
	for i in 3:
		lights.draw_rect(Rect2(1043+i*5,545,3,3),Color(.94,.58,1,.5+.5*sin(beat*2+i)))
