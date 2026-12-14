extends Node2D
## Cosmetic art in world pixels, shared by the in-run rider and locker preview.
var style := 0
var accent := Color.WHITE
var clock := 0.

func configure(hero: String, id: int):
	style = id
	accent = Run.CHARACTERS[hero].accent
	visible = id!=0
	set_process(visible)
	queue_redraw()

func _process(delta: float):
	clock += delta
	queue_redraw()

func _draw():
	match style:
		3:
			for i in 4:
				var t := clock*2.+i*TAU/4.
				var at := Vector2(82*cos(t),-82+28*sin(t)+10*sin(3*t))
				draw_circle(at,12,Color(accent,.18))
				draw_rect(Rect2(at-Vector2.ONE*5,Vector2.ONE*10),accent)
				draw_rect(Rect2(at-Vector2.ONE*2,Vector2.ONE*4),Color.WHITE)
				for j in 3:
					var a := t-.11*(j+1)
					draw_circle(Vector2(82*cos(a),-82+28*sin(a)+10*sin(3*a)),4.-j,Color(accent,.7-j*.2))
		6:
			for side in [-1,1]:
				for i in 6:
					var h := 9.+(1.+sin(clock*7.+i*1.3))*14.
					var pos := Vector2(side*(57+i*8),-20-i*4)
					draw_rect(Rect2(pos-Vector2(3,h),Vector2(6,h)),accent.lerp(Color.CYAN,i*.14))
					draw_rect(Rect2(pos-Vector2(3,h+6),Vector2(6,3)),Color.WHITE)
		9:
			var pos := Vector2(0,-181+4*sin(clock*2.5))
			var crown := PackedVector2Array([pos+Vector2(-27,-15),pos+Vector2(-12,-4),pos+Vector2(0,-23),pos+Vector2(12,-4),pos+Vector2(27,-15),pos+Vector2(21,3),pos+Vector2(-21,3)])
			draw_colored_polygon(crown,Color("ffc646"))
			draw_line(pos+Vector2(-20,9),pos+Vector2(20,9),Color("fff5ae"),4.)
			draw_circle(pos+Vector2(0,-6),5,accent)
			for side in [-1,1]:
				var star := pos+Vector2(side*39,-10+8*cos(clock*3.+side))
				draw_line(star-Vector2(0,6),star+Vector2(0,6),Color.WHITE,2)
				draw_line(star-Vector2(5,0),star+Vector2(5,0),Color.WHITE,2)
