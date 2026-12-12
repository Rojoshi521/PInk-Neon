extends RefCounted
## The same nine two-tone pictograms appear on the roster and live HUD.
const LABELS := {
	"quickdraw": ["Quickdraw", "Switch weapons to gain 20% more damage\nfor 2 seconds."],
	"encore": ["Encore", "Each kill refills 25% of your stowed\nweapon’s magazine."],
	"hot_swap": ["Hot Swap", "Hit a foe with both weapons within 3s to\ntrigger a pink blast. 5s cooldown per foe."],
	"freeze_frame": ["Freeze Frame", "Keep 3 foes in your cone for 0.5s to freeze\nthem for 1.5s. Elites freeze for 0.5s. 8s cooldown."],
	"perfect_focus": ["Perfect Focus", "Gain 5% critical chance per second against\neach foe in your cone, up to 25%."],
	"double_exposure": ["Double Exposure", "Every fifth weapon hit leaves an afterimage\nthat repeats the hit at half damage."],
	"perfect_step": ["Perfect Step", "Dash through a projectile to send a crescent\nslash back. Triggers once per dash."],
	"lone_wolf": ["Lone Wolf", "Deal 25% more damage while exactly one\nenemy is nearby."],
	"shadow_walker": ["Shadow Walker", "Leave colored light to turn invisible for 1.5s.\n8s cooldown."],
}


static func _shape(canvas: CanvasItem, color: Color, coords: Array) -> void:
	var points := PackedVector2Array()
	for i in range(0, coords.size(), 2):
		points.append(Vector2(coords[i], coords[i + 1]))
	canvas.draw_colored_polygon(points, color)
	points.append(points[0])
	canvas.draw_polyline(points, color, 1.15, true)


static func draw(canvas: CanvasItem, id: String, at: Vector2, width: float, accent: Color, lit := true) -> void:
	canvas.draw_set_transform(at, 0, Vector2.ONE * width / 64.0)
	var ink := Color("#100d1e")
	var neon := accent if lit else accent.lerp(ink, .5)
	var white := Color.WHITE if lit else Color("#858197")
	var edge := PackedVector2Array([Vector2(-31,-19),Vector2(-19,-31),Vector2(31,-31),
		Vector2(31,19),Vector2(19,31),Vector2(-31,31),Vector2(-31,-19)])
	canvas.draw_colored_polygon(edge, ink.lerp(neon, .13))
	canvas.draw_polyline(edge, Color(neon, .66), 1.8, true)
	canvas.draw_line(edge[0], edge[1], neon, 3, true)
	canvas.draw_line(edge[3], edge[4], neon, 3, true)
	match id:
		"quickdraw":
			_shape(canvas, neon, [-21,-13, -10,-13, -17,-3, -25,-3])
			_shape(canvas, neon, [-19,3, -11,3, -17,11, -24,11])
			_shape(canvas, white, [1,-21, 18,-21, 5,-4, 18,-4, -11,23, -4,5, -15,5])
		"encore":
			canvas.draw_arc(Vector2.ZERO, 17, .4, 5.3, 40, neon, 5, true)
			_shape(canvas, neon, [5,-9, 16,-21, 20,-5])
			canvas.draw_line(Vector2(-9,0), Vector2(9,0), white, 5, true)
			canvas.draw_line(Vector2(0,-9), Vector2(0,9), white, 5, true)
		"hot_swap":
			_shape(canvas, neon, [-6,-8, 4,-23, 7,-10, 21,-15, 14,-3, 24,3, 11,7, 13,19, 1,12,
				-10,23, -10,11, -23,13, -15,1, -23,-6, -10,-6, -14,-19])
			_shape(canvas, white, [-3,-4, 3,-10, 4,-3, 11,1, 4,3, -4,11, -3,4, -11,1])
		"freeze_frame":
			for x in [-1,1]:
				for y in [-1,1]:
					canvas.draw_polyline(PackedVector2Array([Vector2(x*9,y*18),Vector2(x*20,y*18),Vector2(x*20,y*8)]), neon, 4, true)
				canvas.draw_rect(Rect2(6*x - 3, -10, 6, 20), white)
		"perfect_focus":
			canvas.draw_circle(Vector2.ZERO, 15, neon, false, 4, true)
			canvas.draw_circle(Vector2.ZERO, 6, white, true, -1, true)
			for i in 4:
				var dir := Vector2.RIGHT.rotated(i * PI / 2)
				canvas.draw_line(dir*11, dir*23, neon, 4, true)
		"double_exposure":
			canvas.draw_set_transform(at, -.23, Vector2.ONE * width / 64.0)
			canvas.draw_rect(Rect2(-19,-18,27,32), neon, false, 4, true)
			canvas.draw_set_transform(at, .14, Vector2.ONE * width / 64.0)
			canvas.draw_rect(Rect2(-8,-14,27,32), ink)
			canvas.draw_rect(Rect2(-8,-14,27,32), white, false, 3, true)
			_shape(canvas, neon, [-5,9, 0,0, 5,5, 10,-2, 16,9])
			canvas.draw_circle(Vector2(1,-6), 3, white, true, -1, true)
		"perfect_step":
			_shape(canvas, neon, [-22,15, -8,4, 4,-9, 10,-22, 12,-10, 6,3, -6,12])
			_shape(canvas, white, [-14,22, 1,13, 13,2, 20,-11, 18,2, 12,11, 3,17])
			_shape(canvas, white, [-13,-18, -11,-12, -5,-10, -11,-8, -13,-2, -15,-8, -21,-10, -15,-12])
		"lone_wolf":
			_shape(canvas, neon, [-21,-21, -6,-13, 6,-13, 21,-21, 17,-2, 21,5, 11,7, 0,22, -11,7, -21,5, -17,-2])
			_shape(canvas, ink, [-16,-7, -3,-2, 0,10, 3,-2, 16,-7, 10,4, 5,5, 0,15, -5,5, -10,4])
			for s in [-1,1]:
				canvas.draw_line(Vector2(5*s,1), Vector2(11*s,-2), white, 2.3, true)
		"shadow_walker":
			_shape(canvas, neon, [-21,5, -13,-12, 0,-21, 13,-12, 21,5, 13,17, 5,21, 14,5, 0,-6, -14,5, -5,21, -13,17])
			for s in [-1,1]:
				_shape(canvas, white, [s*2,8, s*10,3, s*8,9, s*3,12])
	canvas.draw_set_transform(Vector2.ZERO)
