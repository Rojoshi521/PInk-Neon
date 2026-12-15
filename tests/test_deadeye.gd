extends SceneTree
## Run with a renderer to capture a full turnaround and action sheet.
class Actor extends AnimatedSprite2D:
	var sprite = self
	var rig = load("res://scripts/rider_motion.gd").new()
	var velocity := Vector2.ZERO
	var facing := "s"
	var build = {"prestige":"deadeye","transcendent":false}
	var held := ""
	var dash_time := .18
	var dash_timer := .18
	var dash_direction := Vector2.RIGHT
	func weapon(): return held

var hero := "protagonist"
var primary := "pistol"
var form := "deadeye"
var label := "Deadeye"
var suffix := "_gold"
var flash_color := Color("ffbc28")

func special_pose() -> String:
	return {"highscore":"seal","hotwire":"seal","swarm":"seal","volt":"seal","photographer":"camera"}.get(hero,"pistol")

func _initialize():
	call_deferred("_run")

func _run():
	RenderingServer.set_default_clear_color(Color("171424"))
	var run = root.get_node("Run")
	run.new_run(hero)
	var frames = load(run.CHARACTERS[hero].frames)
	var art = load("res://art/"+("trio" if hero in ["swarm","hotwire","highscore"] else hero)+"/"+form+".res")
	for pose in ["idle",special_pose(),"rifle","run","crouch","reference"]:
		for variant in ["",suffix]:
			var tex = art.get_frame_texture(pose+variant,0)
			assert(tex.get_width()>1000 and tex.get_height()>600)
			if DisplayServer.get_name()!="headless":
				var min_height := 430 if form=="juggernaut" and pose=="seal" else 450
				assert(tex.get_image().get_used_rect().size.y>min_height)
	var actors := []
	for i in 24:
		var a = Actor.new()
		a.build.prestige = form
		a.sprite_frames = frames
		a.play("idle_s")
		a.offset.y = -210
		a.position = Vector2(120+240*(i%8),310+355*(i/8))
		a.scale = Vector2.ONE*.665
		if hero in ["photographer","volt","swarm","hotwire","highscore"]: a.scale = Vector2.ONE*.51
		if form=="bulletstorm" and i>=16: a.scale = Vector2.ONE*.54
		root.add_child(a)
		a.add_child(a.rig)
		a.rig.scale = Vector2.ONE*2
		a.rig.configure(hero,frames)
		a.build.transcendent = i>=16
		actors.append(a)
	await process_frame
	for tick in 40:
		for i in actors.size():
			var a = actors[i]
			var j := i%8
			var d: int = j if i<8 else [1,2,2,1,7,2,1,0][j]
			a.facing = ["s","se","e","ne","n","nw","w","sw"][d]
			var dir := Vector2.DOWN.rotated(-d*PI/4)
			var state := "idle"
			var reload_t := -1.
			if i>=8:
				a.held = [primary,"rifle","",primary,"rifle","","",""][j]
				if j in [2,5]:
					a.velocity = Vector2.RIGHT*420
					state = "sprint"
				if j==5 and tick>=34: state = "dash"
				if j==4: state = "crouch"
				if j==3 and hero not in ["swarm","hotwire","highscore"]: reload_t = tick/70.
				if tick==36 and (j in [0,1] or (hero in ["swarm","hotwire","highscore"] and j==3)): a.rig.fire(.21)
				if tick==30 and j==6: a.rig.cast({"highscore":"ricochet_array","hotwire":"spectral_pulse","swarm":"contagion","volt":"afterimage_aug","photographer":"time_fracture"}.get(hero,"repulsion"),Color.CYAN)
				if tick==30 and j==7: a.rig.signature()
			a.rig.step(a,1./60.,state,dir,reload_t)
			assert(a.rig.visible and a.self_modulate.a==0 and a.rig.illustration!=null)
			assert(a.rig.illustration.ascended==a.build.transcendent)
		await process_frame
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_png("res://tests/results/"+label+".png")==OK)
	await _directions(actors)
	if DisplayServer.get_name()!="headless":
		if "--reel" in OS.get_cmdline_user_args(): await _reel(actors)
	var ghost = actors[21].rig.dash_ghost()
	assert(ghost.illustration.ascended and ghost.illustration.c==ghost)
	var afterimage = load("res://scripts/effects/armed_afterimage.gd").new()
	afterimage.pose = ghost
	root.add_child(afterimage)
	assert(ghost.get_parent()==afterimage)
	afterimage.queue_free()
	for a in actors:
		a.build.prestige = ""
		a.rig.step(a,1.,"idle",Vector2.DOWN,-1.)
		assert(a.rig.illustration==null and a.rig.costume==null)
		a.queue_free()
	await process_frame
	var player = load("res://scenes/player.tscn").instantiate()
	assert(run.choose_prestige(form))
	root.add_child(player)
	player.set_physics_process(false)
	player.weapon_index = player.weapon_slots.find("rifle")
	for facing in ["e","se","s","sw","w","nw","n","ne"]:
		player.facing = facing
		player.motion.fire(.1)
		var flash = load("res://scripts/effects/muzzle_flash.gd").new()
		player.add_child(flash)
		player.motion.attach_flash(flash,Vector2.ZERO)
		player.update_animation(.016)
		assert(player.motion.illustration.mount(true).is_finite())
		assert(flash.color==flash_color)
		assert(player.sprite.self_modulate.a==0.)
		await process_frame
	if hero=="swarm":
		assert(player.trio.capacity()==(12 if form=="queen" else 6))
		run.trio_kills = 15
		assert(player.trio.bees()==3)
		player.trio.returning.append({"at":Vector2(90,-110),"age":.25})
		player.trio.queue_redraw()
		await process_frame
		run.trio_kills = 0
	if form=="meltdown":
		for heat in [0,5,10,0]:
			player.trio.heat = heat
			player.update_animation(.016)
			assert(player.motion.illustration.heat==heat)
			player.trio.attack_time = .12
			player.trio.queue_redraw()
			await process_frame
	if form=="tesla":
		for phase in [.16,.08,.02]:
			player.trio.attack_time = phase
			player.trio.queue_redraw()
			await process_frame
	if hero=="volt":
		player.passives.shadow = 1.
		player._update_run(.016,false)
		player.update_animation(.016)
		assert(player.sprite.modulate.a<.5 and player.motion.get_parent()==player.sprite)
		player.passives.shadow = 0.
		player._update_run(.016,false)
		player.update_animation(.016)
		assert(player.sprite.modulate.a==1.)
	for path in run.PrestigeDB.PATHS[hero]+[form]:
		assert(run.choose_prestige(path,true))
		player.update_animation(.1)
		if path in player.motion.ILLUSTRATIONS:
			assert(player.motion.illustration.get_script().resource_path.ends_with(path+"_sprite.gd"))
		else:
			assert(player.motion.illustration==null)
		await process_frame
	run.new_run(hero)
	player.update_animation(.5)
	assert(player.motion.illustration==null and player.motion.costume==null)
	player.queue_free()
	await process_frame
	print(label," turnaround, actions, ascent, ghost and cleanup passed")
	quit()

func _directions(actors: Array):
	for ascended in [true,false]:
		for pose in [special_pose(),"rifle","sprint","crouch","idle"]:
			for i in 8:
				var a = actors[i]
				a.build.transcendent = ascended
				a.facing = ["s","se","e","ne","n","nw","w","sw"][i]
				a.held = pose if pose in ["pistol","rifle"] else ""
				var dir := Vector2.DOWN.rotated(-i*PI/4)
				a.velocity = dir*400 if pose=="sprint" else Vector2.ZERO
				a.rig.step(a,.4,pose,dir,-1.)
				if hero in ["swarm","hotwire","highscore"] and pose=="rifle":
					a.rig.fire(.14)
					a.rig.step(a,.01,"idle",dir,-1.)
					assert(a.rig.illustration.pose()==pose)
				if pose in ["camera","seal"]:
					a.rig.signature()
					a.rig.step(a,.05,"idle",dir,-1.)
					assert(a.rig.illustration.pose()==pose)
				var sprite = a.rig.illustration
				if form=="bulletstorm": assert(sprite.left_view()==(i>=5))
				var key = sprite.pose()
				var p = sprite.panel(key)
				var tex = sprite.texture(key)
				assert(p[0]<p[2] and p[2]<p[1] and p[1]<=tex.get_width())
				assert(p[3]<p[4] and p[4]<p[5] and p[5]<tex.get_height())
				assert(a.rig.costume.ascent==ascended)
				if a.held!="": assert(sprite.mount(true).is_finite())
			await process_frame
	actors[0].build.transcendent = false
	print("80 ",label," pose, direction and palette combinations passed")

func _reel(actors: Array):
	for a in actors: a.hide()
	var pair := [actors[0],actors[16]]
	var file := FileAccess.open("res://tests/results/"+form+"_frames.bin",FileAccess.WRITE)
	for i in 2:
		var a = pair[i]
		a.show()
		a.position = Vector2(530+i*860,825)
		a.scale = Vector2.ONE*(1.38 if form=="master" else 1.6)
		a.rig.special = 0.
		a.rig.shot = 0.
		if form in ["juggernaut","tesla"]: a.rig.illustration.last_hit = -4.
	for tick in 360:
		for a in pair:
			if form=="meltdown": a.rig.illustration.heat = clampi((tick-35)/13,0,10) if tick<320 else 0
			var d: int = 1 if tick<82 or tick>=250 else 2
			a.facing = ["s","se","e"][d]
			a.held = primary if tick>=36 and tick<136 else ("rifle" if tick>=136 and tick<246 else "")
			a.velocity = Vector2.RIGHT*420 if tick>=82 and tick<232 else Vector2.ZERO
			var state := "idle"
			if tick>=82 and tick<99: state="sprint"
			if tick>=203 and tick<214: state="dash"
			if tick>=254 and tick<278: state="crouch"
			if form in ["juggernaut","tesla"]:
				if tick in [24,40,56,72,110,134,158,182]: a.rig.fire(.22)
			elif tick in [47,68,154,162,170,178] or (hero in ["swarm","hotwire","highscore"] and tick in [55,76,108,120,132,146,188,197]): a.rig.fire(.16)
			if tick==285: a.rig.cast({"highscore":"ricochet_array","hotwire":"spectral_pulse","swarm":"contagion","volt":"afterimage_aug","photographer":"time_fracture"}.get(hero,"repulsion"),Color("ffbf40"))
			if tick==319: a.rig.signature()
			a.rig.step(a,1./60.,state,Vector2.DOWN.rotated(-d*PI/4),(tick-99)/36. if hero not in ["swarm","hotwire","highscore"] and tick in range(99,135) else -1.)
		if tick%3==0:
			await process_frame
			await RenderingServer.frame_post_draw
			var frame := root.get_texture().get_image()
			frame.resize(960,540,Image.INTERPOLATE_LANCZOS)
			frame.convert(Image.FORMAT_RGB8)
			var bytes := frame.save_webp_to_buffer(true,.93)
			file.store_32(bytes.size())
			file.store_buffer(bytes)
	file.close()
