extends "res://tests/test_deadeye.gd"

func _initialize():
	hero = "highscore"
	primary = "rifle"
	form = "jackpot"
	label = "Jackpot"
	suffix = "_fortune"
	flash_color = Color("ffd12b")
	var artist = preload("res://scripts/jackpot_sprite.gd").new()
	for fortune in [false,true]:
		artist.ascended = fortune
		for i in 3:
			var coin = artist.texture("coin"+str(i))
			assert(coin.get_width()>=180)
			if DisplayServer.get_name()!="headless":
				assert(coin.get_image().get_pixel(90,90).a>.95)
		if DisplayServer.get_name()!="headless":
			var sprint = artist.texture("run").get_image()
			assert(sprint.get_pixel(1170,404).a==0.)
			assert(sprint.get_pixel(1000,404).a>.95)
			var ref = artist.texture("reference").get_image()
			for pos in [Vector2i(190,344),Vector2i(200,750),Vector2i(950,610),Vector2i(462,600),Vector2i(748,397)]:
				assert(ref.get_pixelv(pos).a==0.)
			assert(ref.get_pixel(418,95).a>.95)
	super._initialize()
