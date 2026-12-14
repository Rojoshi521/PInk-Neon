extends Node2D
## Draw the two camera-facing retaining walls below the playable street.
var corners: PackedVector2Array
var lift: float

func _draw():
	var up := Vector2.UP * lift
	for side in [1,2]:
		var a := corners[side]
		var b := corners[side+1]
		var ink := Color("17172b") if side == 1 else Color("24203a")
		var accent := Color("54dedf") if side == 1 else Color("fa589f")
		draw_colored_polygon(PackedVector2Array([a,b,b+up,a+up]),ink)
		for k in 14:
			var left := a.lerp(b,k/14.)
			var right := a.lerp(b,(k+1)/14.)
			draw_line(left,left+up,Color("0d0d1e"),5)
			for row in int(lift / 54.):
				var y := Vector2.UP * (row*54+29)
				var pane := left.lerp(right,.16)+y
				var end := left.lerp(right,.83)+y
				draw_line(pane,end,Color("0b0b1c"),18)
				if (k*3+row+side)%5 < 2:
					draw_line(pane,end,Color(accent,.55),6)
		draw_line(a+up,b+up,Color("111122"),8)
		draw_line(a+up+Vector2.DOWN*7,b+up+Vector2.DOWN*7,accent,3,true)
