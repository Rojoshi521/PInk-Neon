extends Node2D
## Draws a flat isometric floor grid, so there's something to see you moving across.
## Temporary: it gets replaced by real environments later.

@export var tile_size := Vector2(128, 64) ## Width and height of one diamond tile.
@export var tiles := 40                   ## The grid is this many tiles across.
@export var floor_color := Color(0.09, 0.06, 0.11)
@export var line_color := Color(1.0, 0.2, 0.6, 0.16)
@export var center_color := Color(1.0, 0.3, 0.7, 0.6)


# Converts a grid position (column, row) into a screen position.
func grid_to_screen(col: float, row: float) -> Vector2:
	return Vector2((col - row) * tile_size.x / 2.0, (col + row) * tile_size.y / 2.0)


func _draw() -> void:
	var h := tiles / 2.0
	draw_colored_polygon(PackedVector2Array([
		grid_to_screen(-h, -h), grid_to_screen(h, -h),
		grid_to_screen(h, h), grid_to_screen(-h, h),
	]), floor_color)

	for i in range(tiles + 1):
		var k := -h + i
		draw_line(grid_to_screen(k, -h), grid_to_screen(k, h), line_color, 2.0)
		draw_line(grid_to_screen(-h, k), grid_to_screen(h, k), line_color, 2.0)

	# Highlight the starting tile so you have a landmark.
	draw_polyline(PackedVector2Array([
		grid_to_screen(-0.5, -0.5), grid_to_screen(0.5, -0.5),
		grid_to_screen(0.5, 0.5), grid_to_screen(-0.5, 0.5), grid_to_screen(-0.5, -0.5),
	]), center_color, 3.0)
