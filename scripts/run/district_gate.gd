extends "res://scripts/run/secret_marker.gd"

const SHEET = preload("res://art/terrain/district_gates.svg")
const GATES := ["sakura","meat","net","club","growth","sky","zero","tree"]
const SIZE := Vector2(512,704)


static func gate_frame(id: String, lit: bool) -> Rect2:
	var index := GATES.find(id)
	return Rect2(Vector2(index%4,(index>>2)+(2 if lit else 0))*SIZE,SIZE)


static func sprite(id: String, lit: bool, width: float) -> Sprite2D:
	var art := Sprite2D.new()
	art.texture = SHEET
	art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	art.region_enabled = true
	art.region_filter_clip_enabled = true
	art.region_rect = gate_frame(id,lit)
	art.scale = Vector2.ONE*width/SIZE.x
	return art


func _ready():
	super._ready()
	if role=="vip":
		return
	player = get_tree().get_first_node_in_group("player")
	prop = sprite("tree",taken,174) if role=="lamp" else sprite(room.id,room.open,244)
	prop.offset.y = SIZE.y*.5-284*2
	prop.position.y = -lift
	add_child(prop)


func _process(delta):
	if room.spent or (taken and role=="vip"):
		hide()
		set_process(false)
		return
	clock += delta
	if prop:
		prop.region_rect = gate_frame("tree",taken) if role=="lamp" else gate_frame(room.id,room.open)
		prop.modulate.a = proximity_alpha()
	queue_redraw()


func _draw():
	draw_set_transform(Vector2.UP*lift)
	var k := .5+.5*sin(clock*4.)
	var radius := 125. if role=="door" else (76. if role=="lamp" else 43.)
	var r := radius+8.*k
	var ring := PackedVector2Array([Vector2(-r,0),Vector2(0,-r*.5),Vector2(r,0),Vector2(0,r*.5),Vector2(-r,0)])
	draw_colored_polygon(ring,Color("110c22",.65))
	draw_polyline(ring,Color(tint,.38+.35*k),3,true)
	if role=="vip":
		draw_rect(Rect2(-52,-64,104,54),Color("281444"))
		draw_rect(Rect2(-52,-64,104,54),tint,false,4)
		draw_string(ThemeDB.fallback_font,Vector2(-25,-27),"VIP",0,-1,27,tint)
	if role=="lamp" and taken:
		for i in 9:
			var t := fmod(clock*.42+i*.37,1.)
			var petal := Vector2(sin(i*21.+t*4.)*78,-137.+150.*t)
			draw_line(petal,petal+Vector2(5,-3),Color(tint,sin(t*PI)),4,true)
	else:
		var y := (-195. if role=="lamp" else (-89. if role=="vip" else -258.))+8*k
		draw_polyline([Vector2(-17,y),Vector2(0,y+9),Vector2(17,y)],tint,5,true)

