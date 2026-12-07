extends Node2D
## A door you can go through. Walk up to it and an "E  Enter" prompt appears; press E
## (interact) and the screen fades out, you come out at the paired door (the other side), and
## the screen fades back in. Outside doors pair with a room's door and the other way round.

@export var target_path: NodePath        ## The door on the other side.
@export var prompt := "Enter"            ## Shown after "E".
@export var radius := 120.0              ## How close you have to be.
@export var fade_time := 0.25
@export var height := 0.0                ## How high up the door is (an upstairs door on a landing): screen pixels.

var _near := false
static var _busy := false
static var _fade: ColorRect


func _ready() -> void:
	add_to_group("door")
	z_index = 30            # prompt above everything
	z_as_relative = false


func _process(_delta: float) -> void:
	var p := get_tree().get_first_node_in_group("player") as Node2D
	var near: bool = p != null and p.get("dead") != true and p.global_position.distance_to(global_position) < radius
	if near and not level_ok(p):
		near = false
	if near and not _is_nearest(p):
		near = false
	if near != _near:
		_near = near
		queue_redraw()


## An upstairs door only works for someone up on the landing, a ground door for someone on the ground.
func level_ok(p: Node2D) -> bool:
	if p.get("on_piece") != null:
		return height > 0.0 and absf(float(p.get("height")) - height) < 40.0
	return height <= 0.0


# Only the closest usable door shows its prompt (in case two are near each other).
func _is_nearest(p: Node2D) -> bool:
	var d := p.global_position.distance_to(global_position)
	for other in get_tree().get_nodes_in_group("door"):
		if other != self and other.level_ok(p) and p.global_position.distance_to(other.global_position) < d:
			return false
	return true


func _unhandled_input(event: InputEvent) -> void:
	if _near and not _busy and event.is_action_pressed("interact"):
		get_viewport().set_input_as_handled()
		_go_through()


func _go_through() -> void:
	var target := get_node_or_null(target_path) as Node2D
	var p := get_tree().get_first_node_in_group("player") as CharacterBody2D
	if target == null or p == null:
		return
	_busy = true
	var fade := _fader()
	var tween := create_tween()
	tween.tween_property(fade, "color:a", 1.0, fade_time)
	tween.tween_callback(func():
		p.global_position = target.global_position
		p.velocity = Vector2.ZERO
		# coming out of an upstairs door: he's up on that landing
		if "on_piece" in p:
			p.on_piece = null
			if float(target.get("height")) > 0.0:
				for w in get_tree().get_nodes_in_group("walkable"):
					if w.height_at(target.global_position) >= 0.0:
						p.on_piece = w
						break
		if p.has_method("_update_height"):
			p._update_height()
		var cam := p.get_node_or_null("Camera2D") as Camera2D
		if cam:
			cam.reset_smoothing())
	tween.tween_interval(0.05)
	tween.tween_property(fade, "color:a", 0.0, fade_time + 0.05)
	tween.tween_callback(func(): _busy = false)


# A full-screen black rectangle used for the fade, made once and reused.
func _fader() -> ColorRect:
	if _fade == null or not is_instance_valid(_fade):
		var layer := CanvasLayer.new()
		layer.layer = 50
		get_tree().root.add_child(layer)
		_fade = ColorRect.new()
		_fade.color = Color(0, 0, 0, 0)
		_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
		layer.add_child(_fade)
	return _fade


func _draw() -> void:
	if not _near:
		return
	var font := ThemeDB.fallback_font
	var text := "E  " + prompt
	var size := 22
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var pos := Vector2(-w / 2.0, -230 - height)
	draw_rect(Rect2(pos + Vector2(-10, -24), Vector2(w + 20, 34)), Color(0, 0, 0, 0.6))
	draw_string_outline(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 4, Color(0, 0, 0, 0.9))
	draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(1, 0.8, 0.92))
