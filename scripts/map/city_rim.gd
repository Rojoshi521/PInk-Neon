extends Node2D
## One glowing rim per piece. Hide joined sides whenever the map grows.
const DIRECTIONS := [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]
const HUES := [Color("#c072ff"), Color("#6875ff"), Color("#ff69d6"), Color("#ff4d96")]
const SHADER = preload("res://scripts/shaders/city_rim.gdshader")
static var _neon: ShaderMaterial
var corners: PackedVector2Array
var exposed := [true, true, true, true]
var accents: Array[Color] = []
const Border = preload("res://scripts/map/city_border.gd")
var style := ""
var venue := ""
var borders := {}
var clock := 0.
var redraw_in := 0.
var facade_bounds: Rect2


func _init() -> void:
	if not _neon:
		_neon = ShaderMaterial.new()
		_neon.shader = SHADER
	material = _neon


func _ready() -> void:
	_refresh()
	var start := Vector2(corners[3].x-230,corners[0].y-620)
	var end := Vector2(corners[1].x+230,corners[3].y+40)
	facade_bounds = Rect2(start,end-start)
	redraw_in = posmod(hash(global_position),50)*.001
	if DisplayServer.get_name()!="headless":
		visibility_changed.connect(func(): set_process(is_visible_in_tree()))
	set_process(DisplayServer.get_name()!="headless" and is_visible_in_tree())


func _process(delta: float):
	clock += delta
	redraw_in -= delta
	if redraw_in>0.: return
	redraw_in = maxf(0.,redraw_in+1./20.)
	if not is_visible_in_tree() or (not exposed[0] and not exposed[3]): return
	# The same local clock drives streets, standalone boss arenas and the
	# Workshop. Placement cards inherit their viewport's disabled processing.
	var visible_world := get_canvas_transform().affine_inverse()*get_viewport_rect()
	if not visible_world.intersects(global_transform*facade_bounds): return
	var player = get_tree().get_first_node_in_group("player")
	var director = get_tree().get_first_node_in_group("run_director")
	var combat: bool = not director or director.get("phase") == null or director.phase == director.Phase.FIGHT
	var focus: float = player.global_position.x if player else global_position.x
	animate(visible_world,focus,combat)


func animate(bounds: Rect2, focus: float, combat: bool):
	for side in [0,3]:
		if not borders.has(side): continue
		for entry in borders[side].towers:
			var building = entry[0]
			if building is Sprite2D: continue
			var box := Rect2(building.global_position-Vector2(340,610),Vector2(680,770))
			if bounds.intersects(box):
				building.activity.advance(clock,focus,combat)


func connect_piece(at: Vector2i, layout) -> void:
	connect_grid(at,layout.pieces)


func connect_grid(at: Vector2i, occupied: Dictionary) -> void:
	for i in DIRECTIONS.size():
		exposed[i] = not occupied.has(at+DIRECTIONS[i])
	if is_node_ready(): _refresh()


func _refresh() -> void:
	if style:
		for i in DIRECTIONS.size():
			if exposed[i] and not borders.has(i):
				var face := Border.new()
				face.build(style,i,corners,-position.y,venue,accents[i%accents.size()] if accents else Color.TRANSPARENT)
				borders[i] = face
				add_child(face)
			elif not exposed[i] and borders.has(i):
				borders[i].hide()
				borders[i].queue_free()
				borders.erase(i)
	queue_redraw()


func link_color(color: Color):
	if color not in accents:
		accents.append(color)
		# Rebuild only the cosmetic perimeter, retaining the original venue.
		for face in borders.values():
			face.hide()
			face.queue_free()
		borders.clear()
		_refresh()


func _draw() -> void:
	# Small corner lights keep enclosed members of a set identifiable.
	# Leave the shared edges open, with no barrier across a route.
	for j in accents.size():
		for vertex in corners:
			var point := vertex.move_toward((corners[0]+corners[2])*.5,40.+j*23.)
			draw_circle(point,10.,Color(accents[j],.22))
			draw_circle(point,5.,accents[j])
	for i in DIRECTIONS.size():
		if not exposed[i]:
			continue
		var a := corners[i]
		var b := corners[(i+1)%4]
		var down := Vector2(0, 32)
		var c: Color = HUES[i] if not accents else accents[i%accents.size()]
		var d: Color = HUES[(i+1)%4] if not accents else accents[(i+1)%accents.size()].lightened(.25)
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
