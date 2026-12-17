extends Node2D
## Cosmetic layer between the painted deck and the combat tells. All rear
## machinery clears the 179-unit wall-run strip. Nothing here has collision.
const Grid = preload("res://scripts/map/cell_grid.gd")
const Board = preload("res://scripts/map/encore_floor.gd")
const Art = preload("res://scripts/map/city_art.gd")
const Terrain = preload("res://scripts/map/arena_terrain.gd")
const Paint = preload("res://scripts/map/terrain_paint.gd")
const PatternLight = preload("res://scripts/map/pattern_light.gd")
const EDGE := Grid.W*4.5
const INK := Color("090b1a")
const STEEL := Color("333753")
const SILVER := Color("8996b1")
const ICE := Color("4af6ff")
const GOLD := Color("ffc452")
const PINK := Color("ff4a9c")
const VIOLET := Color("b077ff")
const LIME := Color("b3fc42")
const CREAM := Color("fff1d2")
const LIGHTS := {
	"rampage":[Color("ff5124"),GOLD], "rummage":[LIME,GOLD], "toxolotl":[LIME,ICE],
	"pinch":[PINK,GOLD], "madame_static":[VIOLET,ICE], "sold_out":[Color("ff5259"),GOLD],
	"prism":[ICE,PINK], "crescendo":[VIOLET,GOLD], "rgb01":[PINK,ICE], "zero":[Color.WHITE,ICE],
}
var arena: String
var boss
var t := 0.
var action := ""
var intensity := 0.
var board
var tiles := {}
var floor_preview := Node2D.new()


func _ready():
	# Stop moving patterns at the rim. Elevated fields already fit their decks.
	var mask := ShaderMaterial.new()
	mask.shader = preload("res://scripts/map/arena_light.gdshader")
	mask.set_shader_parameter("centre",position)
	mask.set_shader_parameter("half_width",EDGE*2.)
	for lamp in get_parent().get_children():
		if lamp is PatternLight:
			for field in lamp.fields:
				if field.lift==0.: field.material = mask
	tiles = Terrain.floor_tiles(arena)
	# Standalone cell previews have no director. In a run StreetTerrain
	# takes over the same tiles and draws their live effects and warnings.
	floor_preview.z_index = 1
	add_child(floor_preview)
	floor_preview.draw.connect(_paint_preview)
	board = get_parent().get_node_or_null("EncoreFloor")
	if not board: board = get_parent().get_node_or_null("ArcadeFloor")
	for i in 2:
		var hue: Color = LIGHTS[arena][i]
		var s := 1 if i else -1
		# Low reflected colour across the back tiles. Keep the central
		# combat plane clear and the actual light fixtures independent.
		for j in 3:
			var x := 260.+j*390.
			var center := Vector2(s*x,x*.5-EDGE-22)
			Art.pool(self,center,Vector2(864,529),Color(hue,.13))
			get_child(-1).z_index = 0


func _paint_preview():
	for tile in tiles.values():
		Paint.floor_tile(floor_preview,tile,Board.pos(tile.key),t,Terrain.Tile.warning(tile,t))


func _process(delta: float):
	var prev := int(t*18.)
	t += delta
	if prev==int(t*18.): return
	if floor_preview.visible: floor_preview.queue_redraw()
	if is_instance_valid(boss):
		intensity = 1.-clampf(boss.health/maxf(1.,boss.max_health),0.,1.)
		if arena=="zero":
			action = boss.action
		elif is_instance_valid(boss.arcade) and boss.arcade.active:
			action = boss.arcade.active
		else:
			action = boss.rig.action
	else:
		action = ""
	if arena=="prism":
		var power := .15 if action=="blackout" else 1.
		modulate = Color(power,power,power)
		get_parent().get_node("Rim").modulate = modulate
		get_parent().get_node("ArenaFloor").modulate = modulate
		get_parent().get_node("Floor").modulate = Color("75728f") if action=="blackout" else Color.WHITE
	if is_visible_in_tree(): queue_redraw()


# Local x runs out from the back corner along a wall. y stays upright.
func face(side: int, x: float, y: float, label_width := 0.):
	# Reverse the local axis for legible lettering on the left wall.
	var anchor := Vector2(side*x,x*.5+y-EDGE)
	var axis := Vector2(side,.5)
	if side<0 and label_width>0:
		anchor += axis*label_width
		axis = -axis
	draw_set_transform_matrix(Transform2D(axis,Vector2.DOWN,anchor))


func crown(x: float, y: float, angle := 0., size := Vector2.ONE):
	draw_set_transform(Vector2(x,y-EDGE),angle,size)


func flat(at := Vector2.ZERO, angle := 0.):
	draw_set_transform_matrix(Transform2D(Vector2.RIGHT.rotated(angle)*Vector2(1,.5),
		Vector2.DOWN.rotated(angle)*Vector2(1,.5),at))


func box(x: float, y: float, w: float, h: float, depth: float, paint: Color):
	var a := Vector2(x,y)
	var b := a+Vector2(w,0)
	var c := b+Vector2(0,h)
	var d := Vector2(depth,-depth)
	draw_colored_polygon([b,c,c+d,b+d],paint.darkened(.52))
	draw_colored_polygon([a,b,b+d,a+d],paint.lightened(.16))
	draw_rect(Rect2(x,y,w,h),paint)
	draw_polyline([a,a+d,b+d,c+d,c,b,b+d],INK,5,true)
	draw_rect(Rect2(x,y,w,h),INK,false,5)
	draw_line(a+Vector2(2,4),b+Vector2(-2,4),Color(CREAM,.32),3,true)
	if h>94. and w>100.:
		draw_line(b+d*.66,b+d*.66+Vector2.DOWN*h,Color(INK,.48),4,true)
		draw_line(b+Vector2(3,0),c+Vector2(3,0),Color(SILVER,.22),2,true)
		for p in [a+Vector2(9,9),b+Vector2(-9,9),c-Vector2(9,9),a+Vector2(9,h-9)]:
			draw_circle(p,4,INK)
			draw_circle(p-Vector2.ONE,2,SILVER)


func tube(a: Vector2, b: Vector2, hue: Color, width := 6.):
	draw_line(a,b,Color(hue,.095),width+22,true)
	draw_line(a,b,Color(hue,.24),width+8,true)
	draw_line(a,b,hue,width,true)
	draw_line(a,b,hue.lightened(.63),width*.36,true)


func bulb(p: Vector2, r: float, color: Color):
	draw_circle(p,r*2.6,Color(color,.085))
	draw_circle(p,r*1.5,Color(color,.25))
	draw_circle(p,r,color)
	draw_circle(p,r*.55,color.lightened(.65))


func star(p: Vector2, r: float, color: Color):
	draw_colored_polygon([p-Vector2(0,r),p+Vector2(.19,-.19)*r,p+Vector2(.83,0)*r,
		p+Vector2(.19,.19)*r,p+Vector2(0,r),p+Vector2(-.19,.19)*r,p-Vector2(.83,0)*r,
		p-Vector2(.19,.19)*r],color)


func ring(p: Vector2, r: float, hue: Color, w := 6.):
	draw_circle(p,r,Color(hue,.16),false,w+14,true)
	draw_circle(p,r,hue,false,w,true)


func badge(label: String, center: Vector2, size: int, hue: Color):
	var font := ThemeDB.fallback_font
	var half := font.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x*.5
	var start := center+Vector2(-half,size*.35)
	draw_string_outline(font,start,label,HORIZONTAL_ALIGNMENT_LEFT,-1,size,8,INK)
	draw_string(font,start,label,HORIZONTAL_ALIGNMENT_LEFT,-1,size,hue)
