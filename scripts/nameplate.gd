extends Node2D
## The name and health bar floating above a character's head.
## The owner sets name_text, health and max_health; this just draws them.

var name_text := "":
	set(value):
		if name_text==value: return
		name_text = value
		queue_redraw()
var health := 100.0:
	set(value):
		if health==value: return
		health = value
		set_process(true)
		queue_redraw()
var max_health := 100.0:
	set(value):
		if max_health==value: return
		max_health = value
		queue_redraw()
var bar_width := 90.0:
	set(value):
		bar_width = value
		queue_redraw()
var name_color := Color(1.0, 0.75, 0.9):
	set(value):
		name_color = value
		queue_redraw()
var status := "":            # "!" = hunting you, "?" = looking for you, "" = nothing
	set(value):
		if status==value: return
		status = value
		set_process(true)

var _shown_health := 100.0   # the white "just lost" chunk shrinks down to the real health
var _last_status := ""
var _status_pop := 0.0       # makes a new "!" or "?" pop in bigger


func _ready() -> void:
	z_index = 20          # always above characters and effects
	z_as_relative = false
	_shown_health = health
	set_process(status!="")


func _process(delta: float) -> void:
	if _shown_health > health:
		_shown_health = maxf(health, _shown_health - max_health * 0.8 * delta)
	else:
		_shown_health = health
	if status != _last_status:
		_last_status = status
		_status_pop = 1.0
	_status_pop = maxf(_status_pop - delta * 5.0, 0.0)
	if _shown_health==health and not _status_pop: set_process(false)
	queue_redraw()


func _draw() -> void:
	var font := ThemeDB.fallback_font
	var size := 16
	# Name, with a dark outline so it reads on any background.
	var w := font.get_string_size(name_text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var pos := Vector2(-w / 2.0, -12)
	draw_string_outline(font, pos, name_text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 4, Color(0, 0, 0, 0.8))
	draw_string(font, pos, name_text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, name_color)

	# Health bar: dark back, white "just lost" chunk, then the real health on top.
	var r := Rect2(-bar_width / 2.0, -4, bar_width, 9)
	draw_rect(r.grow(2), Color(0, 0, 0, 0.75))
	var frac := clampf(health / max_health, 0.0, 1.0)
	var shown := clampf(_shown_health / max_health, 0.0, 1.0)
	draw_rect(Rect2(r.position, Vector2(r.size.x * shown, r.size.y)), Color(1, 1, 1, 0.85))
	var fill := Color(1.0, 0.2, 0.45).lerp(Color(1.0, 0.75, 0.2), 0.0 if frac > 0.35 else 1.0 - frac / 0.35)
	draw_rect(Rect2(r.position, Vector2(r.size.x * frac, r.size.y)), fill)
	draw_rect(r, Color(1, 0.5, 0.75, 0.6), false, 1.0)

	# "!" (hunting you) or "?" (looking for you) above the name.
	if status != "":
		var s := int(30 * (1.0 + 0.7 * _status_pop))
		var col := Color(1.0, 0.25, 0.3) if status == "!" else Color(1.0, 0.85, 0.3)
		var sw := font.get_string_size(status, HORIZONTAL_ALIGNMENT_LEFT, -1, s).x
		var sp := Vector2(-sw / 2.0, -34)
		draw_string_outline(font, sp, status, HORIZONTAL_ALIGNMENT_LEFT, -1, s, 6, Color(0, 0, 0, 0.85))
		draw_string(font, sp, status, HORIZONTAL_ALIGNMENT_LEFT, -1, s, col)
