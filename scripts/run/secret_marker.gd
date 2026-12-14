extends Area2D
## Non-blocking world clue. Only a sealed cracked panel receives player shots.
const City = preload("res://scripts/map/city_art.gd")
var room: Dictionary
var role := "door"
var lift := 0.
var clock := 0.
var seen := false
var taken := false
var tint: Color
var prop: Sprite2D

func _ready():
	collision_layer = 0
	collision_mask = 0
	monitoring = false
	z_index = 3
	tint = room.data[1]
	if role=="door" and room.id=="den":
		collision_layer = 1<<10
		var shape := CollisionShape2D.new()
		shape.shape = RectangleShape2D.new()
		shape.shape.size = Vector2(145,62)
		add_child(shape)
	if role=="door" and room.id=="arcade":
		prop = City.sprite("arcade",162)
		prop.position.y = -lift
		add_child(prop)


func hit(damage: float, at: Vector2, _direction: Vector2, info: Dictionary):
	if damage>0 and info.get("player",false) and absf(global_position.y-at.y-lift-100)<115:
		crack()


func crack():
	if room.id=="den" and not room.open:
		room.open = true
		seen = true
		set_deferred("collision_layer",0)
		MenuAudio.play("vault")
		queue_redraw()


func _process(delta):
	if taken or room.spent:
		hide()
		set_process(false)
		return
	clock += delta
	if prop:
		prop.modulate.a = .38 if fmod(clock,2.)<.18 or fmod(clock,2.)>.94 and fmod(clock,2.)<1.02 else 1.
	queue_redraw()


func _draw():
	var ink := Color("100d22")
	var glow := .6+.4*sin(clock*4)
	draw_set_transform(Vector2.UP*lift)
	if role!="door":
		var tile := Rect2(-25,-48+glow*9,50,32)
		draw_rect(tile,ink)
		draw_rect(tile,tint,false,3)
		draw_rect(Rect2(tile.position+Vector2(4,6),Vector2(42,6)),tint)
		for i in (3 if role=="code" else 1):
			draw_rect(Rect2(tile.position+Vector2(6+i*12,18),Vector2(7,8)),Color.WHITE)
		return
	if room.id=="market":
		for side in [-1,1]:
			var edge := Vector2(55*side,0)
			draw_line(edge,edge+Vector2(44*side,-34),ink,26)
			draw_line(edge,edge+Vector2(44*side,-34),Color(tint,.25+glow*.45),4)
		if not room.open:
			draw_string(ThemeDB.fallback_font,Vector2(-50,0),"OFFLINE",HORIZONTAL_ALIGNMENT_CENTER,100,16,Color(tint,.7))
			return
	if room.id=="clinic":
		for i in 3:
			var tail := Vector2(40+i*32,35+i*16)
			draw_polyline([tail+Vector2(3,11),tail,tail+Vector2(15,-1)],Color(tint,.55+.45*sin(clock*4+i)),5,true)
	if room.id=="den" and not room.open:
		var slab := PackedVector2Array([Vector2(-76,-108),Vector2(76,-32),Vector2(76,34),Vector2(-76,-42)])
		draw_colored_polygon(slab,Color("383149"))
		draw_polyline([slab[0],slab[1],slab[2],slab[3],slab[0]],ink,5)
		draw_polyline([Vector2(-21,-96),Vector2(4,-61),Vector2(-9,-55),Vector2(23,-21),Vector2(6,0)],Color(tint,.4+glow*.6),5)
		return
	draw_set_transform(Vector2.UP*lift,0,Vector2(1,.5))
	var hatch := PackedVector2Array([Vector2(0,-80),Vector2(95,0),Vector2(0,80),Vector2(-95,0)])
	draw_colored_polygon(hatch,ink)
	draw_polyline([hatch[0],hatch[1],hatch[2],hatch[3],hatch[0]],Color(tint,.4+glow*.5),5)
	for i in range(-2,3):
		var w := 55-absi(i)*15
		draw_line(Vector2(-w,i*16),Vector2(w,i*16),tint.darkened(.65),6)
	if room.id=="arcade":
		return
	var at := Vector2(0,-lift-50-glow*9)
	draw_set_transform(at)
	draw_circle(Vector2.ZERO,32,Color(ink,.9))
	draw_arc(Vector2.ZERO,32,0,TAU,36,Color(tint,.4+.6*glow),3,true)
	if room.id=="clinic":
		draw_line(Vector2(-18,0),Vector2(18,0),Color(tint,glow),10)
		draw_line(Vector2(0,-18),Vector2(0,18),Color(tint,glow),10)
	else:
		var glyph := "?" if room.open else str(room.data[2])
		draw_string(ThemeDB.fallback_font,Vector2(-32,10),glyph,HORIZONTAL_ALIGNMENT_CENTER,64,26,tint)
