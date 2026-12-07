extends Control
## The glowing neon box around the selected main menu item. Gently pulses.
## START GAME already has a box drawn in the background video, so for that one this just
## makes the existing box glow brighter instead of drawing a second box.

var selected_rect := Rect2()
var baked_box := false
var color := Color(1.0, 0.25, 0.65)
var _time := 0.0


func _ready() -> void:
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD # glow: brightens what's underneath
	material = mat
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func _draw() -> void:
	var pulse := 0.75 + 0.25 * sin(_time * 4.0)
	var r := selected_rect
	if baked_box:
		# Brighten the box that's already in the picture.
		r = r.grow(2)
		for i in 4:
			draw_rect(r.grow(i * 4), Color(color, 0.10 * pulse), false, 4.0)
		draw_rect(r, Color(color, 0.35 * pulse), false, 3.0)
		return
	# Draw a box like the START GAME one around this item.
	r = r.grow_individual(48, 10, 48, 10)
	for i in 4:
		draw_rect(r.grow(i * 4), Color(color, 0.08 * pulse), false, 4.0)
	draw_rect(r, Color(color, 0.85 * pulse), false, 3.0)
	draw_rect(r.grow(-3), Color(color, 0.10 * pulse)) # faint inner glow
	# The little play arrow, like the one beside START GAME.
	var mid := r.position.y + r.size.y / 2.0
	var ax := r.position.x + 16.0
	draw_colored_polygon(PackedVector2Array([
		Vector2(ax, mid - 9), Vector2(ax + 13, mid), Vector2(ax, mid + 9)]), Color(1, 0.85, 0.95, pulse))
	# Side lines, like the START GAME box has.
	draw_line(Vector2(r.position.x - 70, mid), Vector2(r.position.x - 12, mid), Color(color, 0.6 * pulse), 3.0)
	draw_line(Vector2(r.end.x + 12, mid), Vector2(r.end.x + 70, mid), Color(color, 0.6 * pulse), 3.0)
