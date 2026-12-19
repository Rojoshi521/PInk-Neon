extends Node2D
## The exit shares the chest's placement, interaction and recovery on stairs.
## Only reward rounds spawn the chip sprite and show the chip picker.

const City = preload("res://scripts/map/city_art.gd")
const FloatText = preload("res://scripts/effects/float_text.gd")

@export var height_px := 120.0        ## how tall it is on screen
@export var open_radius := 120.0      ## how close you have to be to open it

var golden := false
var exit_only := false
var director: Node = null
var _sprite: Sprite2D
var _light: PointLight2D
var _t := 0.0
var _drop := 1.0                      # 1 = still up in the air, 0 = landed
var _opened := false
var _near := false
var lift := 0.
var _level_mismatch := 0.0
var _from := Vector2.INF


func from_wreckage(origin: Vector2,tint: Color):
	_from = to_local(origin)
	_light.color = tint


func _ready() -> void:
	if exit_only:
		_drop = 0.
		return
	# Keep the collectible distinct from the workshop's chip cargo.
	_sprite = Sprite2D.new()
	_sprite.name = "Sprite"
	City.atlas_skin(_sprite, "chip", height_px * .94, Vector2(.5,.9))
	add_child(_sprite)
	_light = PointLight2D.new()
	var g := GradientTexture2D.new()
	var grad := Gradient.new()
	grad.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
	g.gradient = grad
	g.fill = GradientTexture2D.FILL_RADIAL
	g.fill_from = Vector2(0.5, 0.5)
	g.fill_to = Vector2(1.0, 0.5)
	g.width = 256
	g.height = 256
	_light.texture = g
	_light.color = Color(1.0, 0.4, 0.85)
	_light.energy = 1.2
	_light.texture_scale = 2.2
	_light.scale = Vector2(1, 0.55)
	if golden:
		_light.color = Color("ffcf46")
		_sprite.self_modulate = Color(1.7,1.25,.22)
	add_child(_light)
	var tw := create_tween()
	tw.tween_property(self, "_drop", 0.0, 0.6).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)


func _process(delta: float) -> void:
	_t += delta
	if not exit_only:
		_sprite.position.y = -lift - _drop * 600.0 - (0.0 if _opened else 3.0 * sin(_t * 2.5)) * (1.0 - _drop)
		if _from.is_finite() and not _opened:
			var travel := smoothstep(.02,.60,_t)
			var end := Vector2(0,-lift-3.*sin(_t*2.5))
			_sprite.position = _from.lerp(end,travel)-Vector2.DOWN*225.*sin(PI*travel)
			_sprite.modulate.a = smoothstep(.0,.13,_t)
			_light.position.x = _sprite.position.x
		_light.position.y = _sprite.position.y if _from.is_finite() else -lift
		_light.energy = (1.0 + 0.3 * sin(_t * 3.0)) * (0.4 if _opened else 1.0)
	var p := get_tree().get_first_node_in_group("player") as Node2D
	_near = false
	if p and not _opened and _drop<=.01 and (not director or director.stations.encounter.is_empty()):
		_near = within_reach(p)
		# A last-hit dash can carry the player off the drop's landing.
		# Recover only after lingering directly beside it on another level.
		var beside := ((p.global_position - global_position) * Vector2(1, 2)).length() <= open_radius
		_level_mismatch = _level_mismatch + delta if beside and not _near else 0.0
		if _level_mismatch >= 4.0:
			global_position = p.global_position
			lift = p.height
			z_index = 1 if p.on_piece else 0
			_level_mismatch = 0.0
			_near = true
	queue_redraw()


func within_reach(actor: Node2D) -> bool:
	var d := actor.global_position - global_position
	var rise: float = actor.height-lift
	if absf(rise)<50. and Vector2(d.x,d.y*2.).length()<=open_radius:
		return true
	# When a ramp overlaps a landing, honor the visible pad underfoot.
	return exit_only and Vector2(d.x,(d.y-rise)*2.).length()<=open_radius


func ready_to_open(actor: Node2D) -> bool:
	return (can_process() and not _opened and _drop <= .01 and is_instance_valid(actor)
		and not actor.dead and director and director.phase == director.Phase.CHEST)


func try_open(actor: Node2D, remote := false) -> bool:
	if not ready_to_open(actor) or (not remote and not within_reach(actor)):
		return false
	_opened = true
	if exit_only:
		get_viewport().set_input_as_handled()
		MenuAudio.play("route")
		director.chest_opened()
		return true
	MenuAudio.play("chest")
	get_viewport().set_input_as_handled()
	FloatText.show_at(get_parent(), global_position + Vector2(0, -height_px - lift - 40), "CHEST OPENED", Color(1.0, 0.5, 0.9), 22)
	var tw := create_tween()
	tw.tween_property(_sprite, "scale", _sprite.scale * Vector2(1.15, 0.85), 0.08)
	tw.tween_property(_sprite, "scale", _sprite.scale * 1.05, 0.12)
	tw.tween_callback(func():
		if director:
			director.chest_opened())
	return true


## Picked a chip: the chest fades away.
func vanish() -> void:
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 0.0, 0.8)
	tw.tween_callback(queue_free)


func _draw_exit():
	var ink := Color("100c21")
	var mint := Color("57ffe1")
	# _draw has already moved the canvas up to the walkable surface.
	var y := 0.
	var pad := PackedVector2Array([Vector2(0,y-27),Vector2(54,y),Vector2(0,y+27),Vector2(-54,y),Vector2(0,y-27)])
	draw_colored_polygon(pad.slice(0,4),ink)
	draw_polyline(pad,Color(mint,.22),10.,true)
	draw_polyline(pad,mint,2.5,true)
	for i in 2:
		var p := Vector2(0,y-15-i*19.-5.*sin(_t*4.))
		var arrow := PackedVector2Array([p+Vector2(-21,11),p,p+Vector2(21,11)])
		draw_polyline(arrow,ink,12.,true)
		draw_polyline(arrow,Color.WHITE if i else mint,6.,true)


func _draw() -> void:
	# the beam it rides down on, and a glow on the floor
	var a := 0.6 if not _opened else 0.15
	draw_set_transform(Vector2.UP * lift, 0.0, Vector2(1.0, 0.45))
	draw_circle(Vector2.ZERO, 80.0, Color(0, 0, 0, 0.35))
	draw_circle(Vector2.ZERO, 95.0 + 6.0 * sin(_t * 3.0), Color(1.0, 0.3, 0.8, 0.12 * a / 0.6))
	draw_set_transform(Vector2.UP * lift, 0.0, Vector2.ONE)
	if exit_only:
		_draw_exit()
	elif not _opened:
		var w := 46.0
		draw_rect(Rect2(-w / 2.0, -900, w, 900), Color(1.,.78,.12,.22+.08*sin(_t*5.)) if golden else Color(1.0, 0.35, 0.85, 0.07 + 0.03 * sin(_t * 5.0)))
		draw_rect(Rect2(-w / 6.0, -900, w / 3.0, 900), Color(1.0, 0.7, 0.95, 0.08))
	if _near:
		var font := ThemeDB.fallback_font
		var txt := "[E] GOLD + MICROCHIP" if golden else "[E] OPEN CHEST"
		if exit_only:
			txt = "[E] CONTINUE"
		var tw := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
		var y := -height_px - 30.0
		draw_string_outline(font, Vector2(-tw / 2.0, y), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, 5, Color(0, 0, 0, 0.9))
		draw_string(font, Vector2(-tw / 2.0, y), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(1.0, 0.8, 0.95))
