extends Node2D
## A building drawn in the vertical plane of the cell edge. Local +X runs
## along the curb. Moving (d,-d) goes behind it along the other tile axis.
const INK := Color("090c19")
const GLASS := Color("111524")
const GOLD := Color("ffb454")
const ICE := Color("69eaff")
const PINK := Color("ff599c")
const NAMES := {
	"ramen":"RAMEN", "market":"MARKET", "bar":"BAR", "club":"CLUB",
	"hotel":"HOTEL", "garage":"AUTO", "boutique":"BOUTIQUE", "arcade":"ARCADE",
	"metro":"METRO", "subway":"SUBWAY", "diner":"DINER", "repair":"REPAIR",
	"noodles":"NOODLES", "electronics":"HI-FI", "pharmacy":"PHARMACY",
	"kiosk":"OPEN", "store":"24 / 7", "grocery":"GROCERY", "clinic":"CLINIC",
	"parking":"PARK", "salvage":"SCRAP", "bank":"BANK", "hangar":"HANGAR",
	"factory":"WORKS", "plant":"PLANT", "freezer":"COLD STORE", "grid":"GRID",
	"relay":"RELAY", "server":"DATA", "tower":"UPLINK", "office":"OFFICE",
	"museum":"GALLERY", "flats":"FLATS", "corner_flats":"SUITES", "hq":"HQ",
	"hut":"DEPOT", "corner":"24 / 7", "tunnel":"TRANSIT"
}
const WORKS := ["plant","freezer","factory","grid","garage","salvage","repair","hut","parking","hangar"]
const SIGNAL := ["server","tower","relay"]
var span: float
var height: float
var depth: float
var index: int
var kind: String
var label: String
var steel: Color
var trim: Color
var light: Color
var warm: Color
var facing: int
var activity := preload("res://scripts/map/border_activity.gd").new()


func setup(axis: Vector2, start: float, width: float, slot: int, model: String,
		shade: Color, accent: Color, venue: String, ordinal: int):
	transform = Transform2D(axis,Vector2.DOWN,axis*start)
	span = width
	facing = signi(roundi(axis.x))
	index = slot+(3 if facing<0 else 0)
	kind = model
	var height_cycle := [268,294,228,264,248,297]
	height = height_cycle[index%6]
	if kind in SIGNAL: height += 27
	if kind in ["flats","corner_flats","office","hq","hotel"]: height += 29
	depth = 65.+(index%3)*9
	steel = Color("555c7b").lerp(shade,.32).darkened(.52 if facing<0 else .60)
	trim = steel.lerp(shade,.25)
	light = accent
	warm = [GOLD,ICE,PINK][index%3].lerp(light,.38)
	if slot==1 and venue:
		label = venue
		height = 316.
	elif ordinal%3==1 or (ordinal%3==2 and model in ["bar","kiosk","ramen","diner","market","boutique","arcade"]):
		label = NAMES.get(model,"")
	activity.setup(self,Vector2(_duct_x()+38,-height-54))
	add_child(activity)


func _duct_x() -> float:
	return span-78 if index%2 else 31.


func _box(x: float, y: float, w: float, h: float, d: float, paint: Color):
	# Front, return and roof share vertices, so even the narrow trim follows
	# the grid. The side is always visible on the end of the row.
	var a := Vector2(x,y)
	var b := a+Vector2(w,0)
	var c := b+Vector2(0,h)
	var back := Vector2(d,-d)
	draw_colored_polygon([b,c,c+back,b+back],paint.darkened(.5))
	draw_colored_polygon([a,b,b+back,a+back],paint.lightened(.095))
	draw_rect(Rect2(x,y,w,h),paint)
	draw_polyline([a,a+back,b+back,c+back,c,b,b+back],INK,3,true)
	draw_rect(Rect2(x,y,w,h),INK,false,3)
	draw_line(a+Vector2(1,2),b+Vector2(-1,2),Color(trim,.86),2,true)


func _glow(a: Vector2, b: Vector2, hue: Color, weight: float):
	draw_line(a,b,Color(hue,.10),weight+15,true)
	draw_line(a,b,Color(hue,.27),weight+6,true)
	draw_line(a,b,hue,weight,true)
	draw_line(a,b,hue.lightened(.5),1.5,true)


func _windows(y: float, rows: int, columns: int):
	var step := (span-38)/columns
	for r in rows:
		var top := y+r*44
		draw_rect(Rect2(13,top-4,span-26,41),INK)
		for i in columns:
			var x := 19+i*step
			var col := warm if (i*3+r*7+index)%5<2 else light
			var lit := (i*7+r*5+index*3)%11<5
			var pane := Rect2(x,top,step-5,31)
			draw_rect(pane,col.darkened(.3) if lit else steel)
			draw_rect(Rect2(x,top,step-5,8),col.darkened(.52) if lit else GLASS)
			draw_rect(Rect2(x,top+9,step-5,2),INK)
			if lit:
				draw_rect(Rect2(x+2,top+12,step-9,15),col)
				draw_rect(pane.grow(4),Color(col,.12))
		draw_rect(Rect2(11,top+34,span-22,3),trim)


func _roof(y: float):
	var x := 28. if index%2 else span-95
	var base := y-32
	if kind in ["plant","factory","freezer","salvage"]:
		for k in 2:
			var h := 67.+((k+index)%3)*18.
			var p := Vector2(x+38*k,base-h)
			_box(p.x,p.y,29,h,16,steel)
			draw_rect(Rect2(p.x,p.y+13,28,7),GOLD.darkened(.28))
			draw_rect(Rect2(p.x,p.y+46,28,4),INK)
			_box(p.x-2,p.y-4,33,9,16,GLASS)
	elif kind in SIGNAL:
		_box(x,base-37,54,37,24,steel)
		for k in 3:
			var top := Vector2(x+10+19*k,base-78-(k*41+index*13)%67)
			draw_line(Vector2(top.x,base-37),top,INK,7)
			draw_line(Vector2(top.x,base-37),top,trim,3)
			draw_circle(top,12,Color(light,.16))
			draw_circle(top,5,light)
	else:
		_box(x,base-32,66,32,24,steel)
		for k in 4: draw_rect(Rect2(x+6,base-26+5*k,55,3),INK)
	var duct := _duct_x()
	_box(duct,y-42,52,24,24,GLASS)
	for j in 5:
		var v := Vector2(duct+6+j*9,y-42)
		draw_line(v,v+Vector2(22,-22),INK,3,true)


func _service(y: float):
	# Recessed rolling shutters, bus bars and an illuminated service strip.
	draw_rect(Rect2(35,y,span-70,143),INK)
	for j in 12:
		draw_rect(Rect2(41,y+7+j*11,span-82,8),steel.lightened(.04))
	for x in [13.,span-27]:
		draw_rect(Rect2(x,y,15,145),INK)
		draw_rect(Rect2(x+3,y,8,145),trim)
		for j in 3: draw_rect(Rect2(x-2,y+17+j*47,19,7),GLASS)
	_glow(Vector2(45,y+9),Vector2(span-45,y+9),light,6)
	for j in 5:
		var p := Vector2(span*.5-40+j*17,y+32)
		draw_line(p,p+Vector2(9,-13),GOLD,6,true)


func _draw():
	var y := -height
	_box(0,y,span,height-6,depth,steel)
	# Roof coping and angled seams on the return wall.
	for i in 3:
		var p := Vector2(span+4,y+49+i*62)
		draw_line(p,p+Vector2(depth-8,8-depth),INK,5,true)
		draw_line(p+Vector2.DOWN*4,p+Vector2(depth-8,12-depth),trim,2,true)
	for j in 3:
		var p := Vector2(17+58*j,y)
		draw_line(p,p+Vector2(depth,-depth),GLASS,2,true)
	_roof(y)
	_box(0,y-4,span,17,10,GLASS)
	draw_rect(Rect2(5,y+15,span-10,8),INK)
	for x in [5.,span-11]:
		draw_rect(Rect2(x,y+24,6,height-34),trim)
		for k in 5: draw_rect(Rect2(x,y+33+k*42,6,6),INK)
	# Leave the top storey to the independently animated sign or gallery.
	var top := y+(105 if label else 112)
	if kind in WORKS:
		_service(top)
	elif kind in SIGNAL:
		for j in 3:
			var x := 17+j*(span-28)/3.
			draw_rect(Rect2(x,top,(span-40)/3.,170),INK)
			for k in 10:
				var p := Vector2(x+6,top+10+k*16)
				draw_line(p,p+Vector2(34,0),trim,6)
				draw_circle(p+Vector2(41,0),3,light if (k+j)%3 else warm)
	elif kind in ["metro","subway","tunnel"]:
		draw_rect(Rect2(14,top,span-28,164),INK)
		for j in 4:
			draw_rect(Rect2(24+j*8,top+10+j*10,span-48-j*16,147-j*10),steel,false,4)
		_glow(Vector2(28,top+14),Vector2(span-28,top+14),light,6)
	elif kind in ["museum","bank"]:
		for j in 5:
			var x := 19+j*(span-42)/5.
			_box(x,top,19,132,10,trim)
			draw_rect(Rect2(x+5,top+5,3,122),steel)
	else:
		_windows(top,maxi(1,floori((-top-18)/44.)),5 if index%2 else 4)
		if kind in ["club","bar","arcade","hotel"]:
			for x in [10.,span-10]:
				_glow(Vector2(x,top),Vector2(x,-29),light,5)
