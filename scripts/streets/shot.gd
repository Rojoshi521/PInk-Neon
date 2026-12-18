extends "res://scripts/effects/bullet.gd"
## Variant art on the same swept floor ray used for all enemy fire.
const Art = preload("res://scripts/streets/props.gd")
var style := ""
var suit := 0


func _ready():
	super._ready()
	if style in ["card","quill"]: material = shared_material(true)


func _draw():
	match style:
		"card":
			Art.paint(self,Art.HEART+suit,Vector2.ZERO,32.,_traveled*.018)
		"quill":
			Art.paint(self,Art.QUILL,Vector2(-16,0),64.)
		"note":
			draw_line(Vector2(0,-2),Vector2(0,-24),color,5.)
			draw_line(Vector2(0,-24),Vector2(12,-20),color,6.)
			draw_circle(Vector2(-5,0),9,color)
			draw_circle(Vector2(-4,-2),4,Color.WHITE)
		"web":
			for i in 3:
				var v := Vector2.from_angle(i*PI/3)*21.
				draw_line(-v,v,color,2.)
			draw_arc(Vector2.ZERO,14.,0.,TAU,7,color,2.)
			draw_circle(Vector2.ZERO,6.,Color.WHITE)
		_: super._draw()
