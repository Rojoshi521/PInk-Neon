extends "res://tests/test_deadeye.gd"

func _initialize():
	hero = "highscore"
	primary = "rifle"
	form = "glitch"
	label = "Glitch"
	suffix = "_fatal"
	flash_color = Color("34fff6")
	var artist = preload("res://scripts/glitch_sprite.gd").new()
	if DisplayServer.get_name()!="headless":
		for fatal in [false,true]:
			artist.ascended = fatal
			var ref = artist.texture("reference").get_image()
			for point in [Vector2i(443,55),Vector2i(745,355),Vector2i(678,364)]:
				assert(ref.get_pixelv(point).a==0.)
			assert(ref.get_pixel(595,266).g>.8 if fatal else ref.get_pixel(595,266).g<.1)
			assert(ref.get_pixel(657,271).r>.8 if fatal else ref.get_pixel(657,271).r<.1)
			var attack = artist.texture("rifle").get_image()
			for x in [450,880,1290,1730]:
				assert(attack.get_region(Rect2i(x,0,12,724)).get_used_rect().size==Vector2i.ZERO)
	super._initialize()
