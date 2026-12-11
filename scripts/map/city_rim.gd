extends Node2D
## One glowing rim per piece. Hide joined sides whenever the map grows.
const DIRECTIONS := [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]
const HUES := [Color("#c072ff"), Color("#6875ff"), Color("#ff69d6"), Color("#ff4d96")]
const SHADER = preload("res://scripts/shaders/city_rim.gdshader")
static var _neon: ShaderMaterial
var corners: PackedVector2Array
var exposed := [true, true, true, true]


func _init() -> void:
	if not _neon:
		_neon = ShaderMaterial.new()
		_neon.shader = SHADER
	material = _neon


func connect_piece(at: Vector2i, layout) -> void:
	for i in DIRECTIONS.size():
		exposed[i] = not layout.has_piece(at + DIRECTIONS[i])
	queue_redraw()


func _draw() -> void:
	for i in DIRECTIONS.size():
		if not exposed[i]:
			continue
		var a := corners[i]
		var b := corners[(i+1)%4]
		var down := Vector2(0, 32)
		var c: Color = HUES[i]
		var d: Color = HUES[(i+1)%4]
		if i in [1,2]:
			draw_polygon(PackedVector2Array([a,b,b+down,a+down]),
				PackedColorArray([c*.31,d*.31,Color("#130c26"),Color("#130c26")]))
		var cap := a.direction_to(b) * 84
		var wide := cap.orthogonal()
		draw_polygon(PackedVector2Array([a-cap-wide,b+cap-wide,b+cap+wide,a-cap+wide]),
			PackedColorArray([c,d,d,c]), PackedVector2Array([
			Vector2(16,-84),Vector2(1044,-84),Vector2(1044,84),Vector2(16,84)]))
		if i in [1,2]:
			for k in 7:
				var at := a.lerp(b,float(k)/6)
				var hue := c.lerp(d,float(k)/6)
				draw_line(at,at + down,Color(hue,.55 if k in [0,6] else .2),3,true)
