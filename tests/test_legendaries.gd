extends SceneTree

var run
var world
var player
var hub
var picker
var preview := "--preview" in OS.get_cmdline_user_args()

func _initialize():
	call_deferred("_run")


func _snap(file):
	if preview:
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://tests/results/"+file+".png")


func _station(id: String):
	var prop := Node2D.new()
	world.add_child(prop)
	prop.set_meta("station",id)
	var sprite := Sprite2D.new()
	sprite.name = "Sprite"
	prop.add_child(sprite)
	hub.open(prop)
	return prop


func _reward():
	return hub.get_child(-1)


func _run():
	run = root.get_node("Run")
	root.get_node("Settings").loading = true
	root.get_node("MenuAudio").silent_simulation = true
	root.get_node("Settings").menu_music = false
	run.new_run("protagonist")
	run.loadout_done = true
	world = Node2D.new()
	root.add_child(world)
	current_scene = world
	player = load("res://scenes/player.tscn").instantiate()
	world.add_child(player)
	hub = load("res://scripts/run/station_hub.gd").new()
	world.add_child(hub)
	hub.setup(player,world)
	picker = load("res://scripts/run/gold_picker.gd")
	await process_frame
	assert(run.roll_gold(30).size()==14 and not run.install_gold("corruption_king"))
	run.unlock_gold()
	assert(run.roll_gold(30).size()==15)
	var gold = picker.offer(world,["bullet_heaven","black_hole","satellite"],"BOSS REWARD  /  CHOOSE ONE")
	await _snap("legendary")
	gold.choose(0)
	assert(not paused and run.gold==["bullet_heaven"])
	assert(not run.install_gold("bullet_heaven"))
	run.install_gold("black_hole")
	run.install_gold("digital_twin")
	var fx = player.gold_fx
	fx.tick(.1)
	assert(is_instance_valid(fx.twin))
	player.weapon_index = 1
	var before: int = world.get_child_count()
	for i in 10:
		fx.attack(Vector2.RIGHT,10.)
	assert(world.get_child_count()>=before+35)
	run.add_chips(["gunsmith","gunsmith","barrier"])
	var inv = player.get_node("RunInventory")
	inv.open()
	inv.cards[5].mouse_entered.emit()
	await _snap("legendary_inventory")
	inv.close()
	gold = picker.offer(world,["time_debt"],"JACKPOT")
	gold.choose(0)
	assert(paused and gold.incoming=="time_debt")
	gold.choose(9)
	assert(not paused and run.scrap==70)
	var chest = load("res://scripts/run/chip_picker.gd").new()
	chest.choices = ["gunsmith","barrier"]
	chest.gold_id = "gold_afterimage"
	world.add_child(chest)
	if preview:
		for i in 42:
			await process_frame
	await _snap("legendary_chest")
	chest.choose(2)
	chest.get_child(-1).choose(0)
	assert("gold_afterimage" in run.gold and not paused)
	fx.dash()
	assert(fx.echoes.size()==1)
	fx.tick(3.1)
	assert(fx.echoes.is_empty())
	run.new_run()
	assert(run.gold.is_empty() and run.gold_unlocked)
	run.add_chips(["glass_cannon","power_trip","system_failure","high_roller"])
	run.install_gold("corruption_king")
	assert(run.mult("max_health")==1. and run.augment_limit()==4 and not run.drawback("system_failure"))
	chest = load("res://scripts/run/chip_picker.gd").new()
	chest.prepare_chest(0,false)
	chest.choices = ["gunsmith","barrier","vampire"]
	world.add_child(chest)
	assert(chest.choose_two)
	chest.choose(0)
	chest.choose(0)
	assert(not paused)
	run.new_run()
	run.scrap = 180
	var slots = _station("slots")
	# Find a seed for the jackpot roll, without changing the odds.
	var jackpot_seed := 0
	for i in 1000:
		seed(i)
		if randf()<.03:
			jackpot_seed=i
			break
	seed(jackpot_seed)
	hub.menu._spin()
	assert(slots.get_meta("spent") and paused and _reward().title=="JACKPOT")
	var prize = _reward()
	var claim := InputEventKey.new()
	claim.keycode = KEY_1
	claim.pressed = true
	prize._input(claim)
	assert(paused and not prize.closed and run.gold.is_empty())
	while prize.clock < prize.Jackpot.REVEAL:
		await process_frame
	prize._input(claim)
	assert(not paused and run.gold.size()==1 and run.scrap==174)
	run.new_run()
	run.scrap = 180
	var machine = _station("exchange")
	var stock: Array = machine.get_meta("gold_stock")
	hub.menu._gold_refresh()
	assert(run.scrap==150 and machine.get_meta("gold_stock").all(func(id):return id not in stock))
	await _snap("legendary_exchange")
	hub.menu._gold_buy(machine.get_meta("gold_stock")[0])
	_reward().choose(0)
	assert(run.scrap==0 and run.gold.size()==1 and machine.get_meta("spent"))
	var batch := ["gunsmith","gunsmith","gunsmith","gunsmith","gunsmith"]
	run.add_chips(batch)
	var fence = _station("fence")
	hub.menu._fusion_menu()
	hub.menu._fuel("red",[])
	hub.menu._gold_fuse("red",batch)
	assert(run.chips.is_empty() and _reward().choices.size()==1)
	_reward().choose(0)
	hub.open(fence)
	batch = ["wanted","black_heart","heavy_metal"]
	run.add_chips(batch)
	hub.menu._gold_fuse("corrupted",batch)
	assert(run.chips.is_empty() and _reward().choices.size()==3)
	_reward().choose(0)
	hub.open(fence)
	hub.menu._fusion_menu()
	hub.menu.options.get_child(0).pressed.emit()
	assert(_reward().choices.size()==5)
	await _snap("legendary_fusion")
	_reward().choose(0)
	assert(run.gold.size()==2 and not paused)
	run.new_run()
	hub.next_bounty = "pure"
	hub.start_round(world)
	run.augments_used += 1
	hub.end_round()
	assert(not paused)
	hub.next_bounty = "clean"
	hub.start_round(world)
	hub.end_round()
	assert(paused and _reward().choices.size()==3)
	_reward().choose(0)
	run.new_run()
	run.install_gold("neon_god")
	player.in_light = true
	fx.tick(.1)
	assert(run.light_buffs==5)
	run.install_gold("vampire_lord")
	run.install_gold("overkill")
	var foe = load("res://scenes/characters/guard_h1.tscn").instantiate()
	world.add_child(foe)
	foe.position = Vector2(470,0)
	player.health = 50
	fx.dealt(foe,100,100)
	assert(is_equal_approx(player.health,55.))
	fx._transfer(foe.position,10.)
	assert(foe.health<foe.max_health)
	run.new_run()
	run.install_gold("gambler")
	run.install_gold("mirror_universe")
	player.weapon_index = 1
	var weapon = player.weapon_stats[player.weapon()]
	var rolls := []
	for i in 4:
		player.fire(weapon)
		var shots = world.get_children().filter(func(n): return n.get_script()==fx.Bullet and n.info.has("weapon"))
		rolls.append(shots.back().damage)
	assert(rolls.min()!=rolls.max())
	player.invulnerable = 0.
	for i in 40:
		player.hit(1.,Vector2.ZERO,Vector2.LEFT,{"kind":"bullet","attacker":foe})
		if world.get_children().any(func(n): return n.get_script()==fx.Bullet and n.damage==3.):
			break
	assert(world.get_children().any(func(n): return n.get_script()==fx.Bullet and n.damage==3.))
	run.new_run()
	run.install_gold("parasite")
	# Some rigged enemies have an AnimatedSprite2D without a frame library.
	var rig := AnimatedSprite2D.new()
	rig.sprite_frames = null
	var fallback = fx._ghost(rig, Vector2.ZERO, 0., true)
	assert(fallback.texture != null)
	fallback.queue_free()
	rig.free()
	for i in 100:
		fx.killed(foe)
		if not fx.echoes.is_empty():
			break
	assert(not fx.echoes.is_empty())
	run.install_gold("satellite")
	run.install_gold("gold_chain")
	fx.satellite = .01
	fx.tick(.02)
	assert(fx.beam>0)
	fx.killed(foe)
	await process_frame
	run.new_run()
	run.install_gold("time_debt")
	for i in 9:
		await physics_frame
	assert(fx.rewind() and not fx.rewind())
	run.new_run()
	run.install_gold("copy_paste")
	player.abilities.refresh()
	player.abilities.use(0)
	var blasts := func(): return world.get_children().filter(func(n): return n.get_script()==fx.Blast).size()
	assert(blasts.call()>=1)
	for i in 32:
		await physics_frame
	assert(run.augments_used==1 and blasts.call()>=1)
	world.queue_free()
	for i in 5:
		await process_frame
	print("Legendary checks passed")
	quit()
