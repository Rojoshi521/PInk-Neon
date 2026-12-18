extends SceneTree
## Run at 24 fixed FPS with --write-movie res://tests/results/street_foes.avi.
## Each fighter has a separate physics world so attacks stay in their lane.
const Catalog = preload("res://scripts/run/difficulty.gd")
const Metro = preload("res://scripts/metro_ui.gd")
const IDS := ["bouncer","courier","graffiti_artist","paramedic","gambler","","butcher",
	"skater","welder","magician","armadillo","","jellyfish","chameleon","spider","porcupine",
	"anglerfish","kangaroo","conductor","tax_collector","undertaker","locksmith","traffic_controller","marionettist"]
const PAGES := [[1,2,3,4,5,7],[8,9,10,11,13,14],[15,16,17,18],[19,20,21,22,23,24]]
const PINK := Color("ff359a")
const CYAN := Color("59f1ed")
var stage: Node2D
var squad := []


class Mark extends CharacterBody2D:
	var height := 0.
	var dead := false
	var on_piece: Node
	var flash := 0.
	func _ready():
		var body := CollisionShape2D.new()
		body.shape = CircleShape2D.new()
		body.shape.radius = 27.
		add_child(body)

	func hit(_damage,_point,_dir,_info):
		flash = .2

	func _process(delta):
		flash = maxf(0.,flash-delta)
		queue_redraw()

	func _draw():
		var c := Color("ff4687") if flash>0 else Color("6dfcff")
		draw_set_transform(Vector2.ZERO,0,Vector2(1,.5))
		draw_arc(Vector2.ZERO,38,0,TAU,32,c,3.)
		draw_set_transform(Vector2.UP*81.)
		draw_circle(Vector2.ZERO,36.,Color(c,.28 if flash>0 else .09))
		for r in [10.,27.,37.]: draw_arc(Vector2.ZERO,r,0,TAU,28,c,2.)
		for i in 4:
			var v := Vector2.from_angle(i*PI/2.)
			draw_line(v*31.,v*44.,c,5.)


func _initialize():
	call_deferred("_run")


func label(parent, value: String, at: Vector2, size: int, color: Color):
	var text := Label.new()
	text.position = at
	text.text = value
	text.add_theme_font_override("font",Metro.font())
	text.add_theme_font_size_override("font_size",size)
	text.add_theme_color_override("font_color",color)
	parent.add_child(text)


func lane(number: int, slot: int, columns: int):
	var id: String = IDS[number-1]
	var width := 1824/columns
	var pane := SubViewportContainer.new()
	pane.position = Vector2(57+(slot%columns)*width,104+(slot/columns)*467)
	pane.size = Vector2(width-18,446)
	pane.stretch = true
	stage.add_child(pane)
	var vp := SubViewport.new()
	vp.world_2d = World2D.new()
	vp.size = Vector2i(pane.size)
	pane.add_child(vp)
	var bg := ColorRect.new()
	bg.size = pane.size
	bg.color = Color("1c142e")
	vp.add_child(bg)
	bg.draw.connect(func():
		for i in range(-240,width+240,95):
			for s in [-1,1]:
				bg.draw_line(Vector2(i,258),Vector2(i+375*s,446),Color("362443"),1.)
		bg.draw_line(Vector2.ZERO,Vector2(width,0),PINK,4.))
	var world := Node2D.new()
	vp.add_child(world)
	var foe = load(Catalog.ENEMY_SCENES[id]).instantiate()
	var base := Vector2((width-608)/2.+197.,327.)
	var target := Mark.new()
	target.position = base+Vector2(minf(237.,foe.aim_range*.88),0.)
	world.add_child(target)
	foe.position = base
	foe.player = target
	world.add_child(foe)
	if id=="courier": foe.turn = 1
	foe.set_physics_process(false)
	foe.nameplate.hide()
	foe.facing = "e"
	foe._set_state(foe.State.CHASE)
	if id=="paramedic":
		var guard = load(Catalog.ENEMY_SCENES.bouncer).instantiate()
		guard.position = target.position
		world.add_child(guard)
		guard.set_physics_process(false)
		guard.health = 75.
		guard.nameplate.health = guard.health
		target.position += Vector2(108.,0.)
		target.hide()
	if id=="undertaker": foe.moves.memory = Catalog.ENEMY_SCENES.graffiti_artist
	if id=="tax_collector":
		var scrap = load("res://scripts/run/scrap_pickup.gd").new()
		scrap.position = base+Vector2(132.,52.)
		world.add_child(scrap)
	if id=="chameleon": foe.light_hit("blue",null)
	squad.append([foe,base])
	label(vp,"%02d"%number,Vector2(24,16),30,PINK)
	label(vp,id.replace("_"," ").to_upper(),Vector2(86,17),28,Color("fff1db"))
	label(vp,"ROUND %02d"%Catalog.DEBUT[id],Vector2(24,397),18,CYAN)


func _run():
	RenderingServer.set_default_clear_color(Color("100d1c"))
	root.get_node("Run").loadout_done = true
	root.get_node("EnemyAudio").silent_simulation = true
	for page in PAGES.size():
		stage = Node2D.new()
		root.add_child(stage)
		current_scene = stage
		label(stage,"PINK NEON",Vector2(57,16),46,PINK)
		label(stage,"ENEMY MOTION   /   0%d  OF  04"%(page+1),Vector2(1350,31),28,CYAN)
		squad.clear()
		for i in PAGES[page].size(): lane(PAGES[page][i],i,PAGES[page].size()/2)
		for frame in 126:
			for pair in squad:
				var e = pair[0]
				if frame<34:
					e.velocity = Vector2.RIGHT*225. if frame>=11 else Vector2.ZERO
					e.position = pair[1]-Vector2(maxf(0.,34.-maxi(11,frame))*2.6,0)
					e.moves.maintain(1./24.)
					e._update_animation(1./24.)
				elif frame==34 or e.action!="":
					e._physics_process(1./24.)
				else:
					e.moves.maintain(1./24.)
					e._update_animation(1./24.)
			await RenderingServer.frame_post_draw
			if frame in [7,43,55,71]:
				root.get_texture().get_image().save_png("res://tests/results/street_%d_%d.png"%[page,frame])
		current_scene = null
		stage.free()
	quit()
