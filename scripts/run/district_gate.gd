extends "res://scripts/run/secret_marker.gd"

func _ready():
	super._ready()
	var art: String = room.data[3]
	if role=="lamp":
		prop = Sprite2D.new()
		prop.texture = preload("res://art/props/lamp_colors/streetlamp_pink.png")
		prop.centered = false
		prop.offset = -prop.texture.get_size()*Vector2(.5,1)
		prop.scale = Vector2.ONE*210./prop.texture.get_height()
	elif role=="door":
		prop = City.sprite(art,208)
		if room.id=="zero": prop.modulate = Color(.11,.1,.18)
	if prop:
		prop.position.y = -lift
		add_child(prop)


func _process(delta):
	if role=="lamp" and taken:
		prop.modulate = Color(1.7,1,1.5)
		if room.spent:
			hide()
		return
	super._process(delta)


func _draw():
	draw_set_transform(Vector2.UP*lift)
	var k := .6+.4*sin(clock*4.)
	for i in 3:
		var r := 50.+fmod(clock*34.+i*22,66.)
		draw_polyline(PackedVector2Array([Vector2(-r,0),Vector2(0,-r*.48),Vector2(r,0),Vector2(0,r*.48),Vector2(-r,0)]),Color(tint,1.-r/128.),4)
	if role=="vip":
		draw_rect(Rect2(-52,-64,104,54),Color("281444"))
		draw_rect(Rect2(-52,-64,104,54),tint,false,4)
		draw_string(ThemeDB.fallback_font,Vector2(-25,-27),"VIP",0,-1,27,tint)
	elif room.id=="growth":
		for i in 11:
			var x := (i-5)*14.
			draw_polyline(PackedVector2Array([Vector2(x,-126),Vector2(x+10,-110),Vector2(x,-84+k*23+i%3*22)]),tint,5)
	elif room.id=="zero":
		draw_rect(Rect2(-72,-109,144,72),Color.BLACK)
		draw_rect(Rect2(-72,-109,144,72),tint,false,4)
		draw_string(ThemeDB.fallback_font,Vector2(-56,-63),"M   /   00",0,-1,26,tint)
	if role=="lamp" and taken:
		draw_circle(Vector2(0,-142),66,Color(tint,.27))
	if not taken:
		var y := -214.+10*k
		draw_polyline(PackedVector2Array([Vector2(-20,y),Vector2(0,y+13),Vector2(20,y)]),tint,6)

