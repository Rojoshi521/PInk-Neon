extends "res://tests/test_deadeye.gd"

func _initialize():
	hero = "highscore"
	primary = "rifle"
	form = "master"
	label = "GameMaster"
	suffix = "_boss"
	flash_color = Color("ff72bf")
	var artist = preload("res://scripts/master_sprite.gd").new()
	for boss in [false,true]:
		artist.ascended = boss
		for key in ["bot","imp","crown"]:
			var part = artist.texture(key)
			assert(part.get_width()>200)
			if DisplayServer.get_name()!="headless":
				assert(part.get_image().get_used_rect().size.x>=200)
		if DisplayServer.get_name()!="headless":
			var ref = artist.texture("reference").get_image()
			for point in [Vector2i(202,302),Vector2i(930,218),Vector2i(536,83),Vector2i(739,409)]:
				assert(ref.get_pixelv(point).a==0.)
			assert(ref.get_pixel(600,153).a>.9)
			assert(ref.get_pixel(686,705).a>.9)
	super._initialize()
