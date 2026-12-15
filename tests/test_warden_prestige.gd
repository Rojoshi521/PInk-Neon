extends "res://tests/test_deadeye.gd"

func _initialize():
	hero = "swarm"
	primary = "rifle"
	form = "warden"
	label = "Warden"
	suffix = "_prime"
	flash_color = Color("23faff")
	var artist = preload("res://scripts/warden_sprite.gd").new()
	for prime in [false,true]:
		artist.ascended = prime
		assert(artist.texture("idle")==artist.art.get_frame_texture("idle_prime",0))
		assert(artist.texture("guardian").get_size()==Vector2(236,202))
		if DisplayServer.get_name()!="headless":
			var ref = artist.texture("reference").get_image()
			for pos in [Vector2i(161,172),Vector2i(165,584),Vector2i(1002,414)]:
				assert(ref.get_pixelv(pos).a==0.)
			assert(ref.get_pixel(690,520).a>.95)
	super._initialize()
