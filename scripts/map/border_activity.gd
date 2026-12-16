extends Node2D
## Moving parts only. The parent keeps the static roof, walls and shopfront.
const Art = preload("res://scripts/map/street_life_art.gd")
const INK := Color("0a0c19")
const COATS := [Color("b53f79"),Color("4b60a7"),Color("348682"),Color("bc6536")]
static var vapor: GradientTexture2D
var house
var clock := 0.
var phase := 0.
var look := 0.
var watching := false
var font_size := 32
var vent: Transform2D
var plume_age := 0.


func setup(building, outlet: Vector2):
	house = building
	# Steam rises vertically even on the reflected side of an isometric wall.
	vent = house.transform.affine_inverse()
	vent.origin = outlet
	if not vapor:
		vapor = GradientTexture2D.new()
		vapor.width = 64
		vapor.height = 64
		vapor.fill = GradientTexture2D.FILL_RADIAL
		vapor.fill_from = Vector2(.5,.5)
		vapor.fill_to = Vector2(1,.5)
		vapor.gradient = Gradient.new()
		vapor.gradient.offsets = PackedFloat32Array([0.,.42,1.])
		vapor.gradient.colors = PackedColorArray([Color.WHITE,Color(1,1,1,.63),Color(1,1,1,0)])
	if house.label:
		var font := ThemeDB.fallback_font
		while font_size>12 and font.get_string_size(house.label,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x>house.span-36:
			font_size -= 1


func _ready():
	# Cosmetic timing must not consume the run's random sequence.
	phase = posmod(hash(global_position.round()),10007)*.0017
	clock = phase
	plume_age = _cycle(clock)


func advance(time: float, target_x: float, combat: bool):
	clock = time+phase
	plume_age = _cycle(clock)
	var center := to_global(Vector2(house.span*.5,0))
	look = clampf((target_x-center.x)*house.facing/410.,-1.,1.)
	watching = combat and not house.label
	queue_redraw()


func _draw():
	var top: float = -house.height+34
	if house.label:
		_sign(top)
	else:
		_gallery(top)
	_steam()


func _sign(y: float):
	var width: float = house.span
	var hue: Color = house.light
	var band := Rect2(10,y,width-20,54)
	# Keep venue names readable through the brownout and run a glint around
	# the casing. The lamps beneath the letters chase in opposite directions.
	var cycle := fposmod(clock,11.4)
	var dip := cycle<.1 or (cycle>.22 and cycle<.38)
	var level := .46 if dip else .87+.13*sin(clock*3.)
	var neon := hue.lerp(house.warm,.23+.2*sin(clock*1.6))*level
	neon.a = 1.
	draw_rect(band,neon.darkened(.8))
	draw_rect(band,neon,false,2,true)
	var pos := Vector2(10,y+27+font_size*.36)
	if house.facing<0: draw_set_transform(Vector2(width,0),0,Vector2(-1,1))
	var font := ThemeDB.fallback_font
	draw_string_outline(font,pos,house.label,HORIZONTAL_ALIGNMENT_CENTER,band.size.x,font_size,9,Color(neon,.23*level))
	draw_string(font,pos,house.label,HORIZONTAL_ALIGNMENT_CENTER,band.size.x,font_size,neon.lightened(.35*level))
	draw_set_transform(Vector2.ZERO)
	var travel := fposmod(clock*.48,1.)
	var x := 13+(width-62)*travel
	Art.tube(self,Vector2(x,y),Vector2(x+36,y),Color.WHITE.lerp(neon,.45),3)
	for i in 12:
		var k := fposmod(clock*6.-i,12.)
		var lamp := neon.lerp(Color.WHITE,.5) if k<2. else neon.darkened(.12+.72*k/12.)
		draw_rect(Rect2(13+i*(width-24)/12.,y+51,(width-24)/12.-3,5),lamp)
	draw_rect(band.grow(6),Color(hue,.055*level))
	# The pilot lights are on a different circuit from the sign.
	for i in 4:
		draw_rect(Rect2(width-34-i*13,y-16,9,5),hue if lit(i) else INK)


func lit(i: int) -> bool:
	var seconds := 5.8+fmod(phase+i*2.17,5.)
	return fposmod(clock+i*3.21,seconds)<seconds*.58


func _gallery(y: float):
	var width: float = house.span
	var window := Rect2(15,y,width-30,64)
	draw_rect(window.grow(5),INK)
	var wide := floorf(window.size.x*.5)
	var x := 16.
	# A wide viewing bay and two smaller rooms under one lintel.
	for i in 3:
		var w := wide-4 if i==0 else (window.size.x-wide)*.5-4
		var pane := Rect2(x,y,w,62)
		var occupied := i==0 and watching
		var on := occupied or lit(i)
		var color: Color = house.warm if i!=1 else house.light
		if on:
			draw_rect(pane.grow(7),Color(color,.12))
			draw_rect(pane,color.darkened(.46))
			draw_rect(Rect2(x,y+10,w,49),color.darkened(.19))
			draw_rect(Rect2(x,y+11,w,3),color.lightened(.38))
		else:
			draw_rect(pane,house.steel)
			draw_rect(Rect2(x,y+10,w,49),Color("15182b"))
		if occupied:
			_crowd(pane)
		else:
			draw_rect(Rect2(x,y+33,w,4),INK)
			draw_rect(Rect2(x+w*.5-1,y,3,62),INK)
		draw_colored_polygon([Vector2(x+4,y+4),Vector2(x+17,y+4),Vector2(x+6,y+43),Vector2(x,y+43)],Color("e8faff20"))
		x += w+4
	draw_rect(Rect2(10,y+60,width-20,10),INK)
	draw_rect(Rect2(11,y+61,width-22,3),house.trim)
	# Strips above window-only buildings also move when there is no shop.
	var start := 11+(width-69)*(.5+.5*sin(clock*1.9))
	Art.tube(self,Vector2(start,y-14),Vector2(start+46,y-14),house.light,3)


func _crowd(pane: Rect2):
	var pair: bool = (int(phase)+house.index)%3==0
	for i in (2 if pair else 1):
		var t := clock+i*2.7
		var x := pane.get_center().x+(i-.5)*40. if pair else pane.get_center().x
		x += 3.*sin(t*1.6)
		var coat: Color = COATS[(house.index+i)%COATS.size()]
		# Lean toward the action, occasionally raise a hand above the sill.
		var lean := clampf(look+.16*sin(t*2.2),-1.,1.)
		var shoulder := Vector2(x,pane.end.y-12+2*sin(t*2.1))
		# People stand upright behind the sloping frame.
		draw_set_transform_matrix(Transform2D(Vector2(.79,-.395),Vector2(0,.79),shoulder))
		Art.spectator(self,0,0,t,lean,coat)
		var cheer := fposmod(t,6.2)
		if cheer<1.4:
			var side := -1 if i==0 else 1
			var elbow := Vector2(side*22,-8)
			var hand := elbow+Vector2(side*(6+5*sin(cheer*13)),-33*sin(cheer*PI/1.4))
			draw_line(Vector2.ZERO,elbow,coat,10,true)
			draw_line(elbow,hand,INK,9,true)
			draw_circle(hand,5,Color("ffe0ae"))
		draw_set_transform(Vector2.ZERO)


func _cycle(t: float) -> float:
	return fposmod(t,5.7+fmod(phase,2.6))


func _steam():
	if plume_age>=3.65: return
	draw_set_transform_matrix(vent)
	# Each pulse is emitted at the vent. Older puffs expand and drift
	# downwind after the valve closes, fading out before the next pulse.
	for i in 11:
		var age := (plume_age-i*.13)/2.35
		if age<0. or age>=1.: continue
		var wind := age*age*(43.+18.*sin((clock-phase)*.72))
		var curl := sin(i*4.7+age*5.)*(7+20*age)
		var at := Vector2(wind+curl,-age*(144.+18*sin(phase)))
		var size := Vector2(24+75*age,32+79*age)
		var opacity := minf(1.,age*16.)*(1.-age)*.41
		var tint := Color("deefff").lerp(house.light,.21*(1.-age))
		draw_texture_rect(vapor,Rect2(at-size*.5,size),false,Color(tint,opacity))
	draw_set_transform(Vector2.ZERO)
