extends "res://tests/test_deadeye.gd"

func _configure_combo():
	hero = "hotwire"
	primary = "rifle"
	form = "juggernaut"
	label = "Juggernaut"
	suffix = "_colossus"
	flash_color = Color("ffca21")

func _initialize():
	_configure_combo()
	super._initialize()

func _directions(actors: Array):
	await super._directions(actors)
	for actor in actors.slice(0,8):
		var rig = actor.rig
		var dir := Vector2.DOWN.rotated(-actors.find(actor)*PI/4.)
		actor.held = "rifle"
		for prime in [false,true]:
			actor.build.transcendent = prime
			rig.step(actor,3.1,"idle",dir,-1.)
			for key in ["rifle","rifle","upper","seal","rifle"]:
				rig.fire(.26)
				rig.step(actor,.05,"idle",dir,-1.)
				assert(rig.illustration.pose()==key)
				assert(rig.illustration.texture(key)!=null)
				await process_frame
			rig.step(actor,.35,"idle",dir,-1.)
			rig.dash_extension = .85
			assert(rig.illustration.pose()=="charge")
			assert(rig.illustration.texture("charge")!=null)
			rig.dash_extension = 0.
	print(label," combo, timeout, charge and palettes passed")
