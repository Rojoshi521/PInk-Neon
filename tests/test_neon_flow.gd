extends SceneTree
const Flow = preload("res://scripts/neon_flow.gd")
var failed := 0


class Target extends CharacterBody2D:
	var dead := false
	var height := 0.
	var hits := []
	func hit(amount, _at, _dir, info):
		hits.append([info.kind,amount])


func _initialize():
	call_deferred("_run")


func check(ok: bool, message: String):
	if not ok:
		failed += 1
		push_error(message)


func frames(count: int):
	for i in count: await physics_frame


func scoring():
	var f := Flow.new()
	f.finish("Dash")
	f.tick(2.9,false)
	check(not f.finish("Dash") and f.grace<.11,"Dash spam must not refresh")
	f.tick(4.,true)
	f.finish("Wall run")
	check(f.rank==2 and f.points==3 and f.grace==3.,"Long ride preserves chain")
	f.finish("Vault")
	f.finish("Grind",Vector2.ZERO,Vector2.RIGHT)
	check(not f.finish("Grind",Vector2.RIGHT,Vector2.ZERO),"Reverse rail")
	f.kill()
	f.kill()
	check(f.rank==4 and f.points==7,"One point per landing")
	f.finish("Zip line",Vector2.RIGHT,Vector2.DOWN)
	check(not f.finish("Zip line",Vector2.DOWN,Vector2.RIGHT),"Reverse cable")
	check(not f.finish("Zip line",Vector2.RIGHT,Vector2.DOWN),"Repeated cable loop")
	f.finish("Drop")
	check(f.rank==5 and f.points==10,"S rank")
	f.tick(1.1,false)
	f.kill()
	check(f.points==10,"No late landing kill")
	f.begin_dash()
	f.dodge()
	f.dodge()
	f.finish("Wall run")
	f.finish("Dash")
	check(f.drive==8. and f.rank==6,"Example chain reaches S+")
	f.hurt()
	f.tick(7.9,true)
	check(f.points==15 and f.drive<.11,"Fixed Overdrive duration")
	f.tick(.11,false)
	check(f.rank==0 and f.points==0 and f.drive==0.,"Overdrive ended")
	f.finish("Wall run")
	f.finish("Dash")
	f.tick(2.99,false)
	check(f.points==3,"Grace period")
	f.tick(.02,false)
	check(f.points==2 and f.rank==1,"Decay crosses a rank")
	f.tick(1.4,false)
	check(f.points==0 and not f.finish("Elevator"),"Empty chain and passive travel")


func fill(f):
	for kind in ["Dash","Wall run","Slide","Zip line","Jump pad","Grind","Drop","Wall run","Zip line"]:
		f.finish(kind)


func _run():
	scoring()
	var run = root.get_node("Run")
	run.loadout_done = true
	var world := Node2D.new()
	root.add_child(world)
	current_scene = world
	var p = load("res://scenes/player.tscn").instantiate()
	world.add_child(p)
	await frames(3)
	var f = p.flow
	p.start_dash(Vector2.RIGHT)
	for pellet in 8: p.hit(10.,Vector2.ZERO,Vector2.LEFT,{"kind":"bullet"})
	await frames(15)
	check(f.points==3 and p.health==p.max_health,"One perfect dodge per volley, plus dash")
	p.hit(5.,Vector2.ZERO,Vector2.ZERO,{"kind":"melee"})
	check(f.points==1,"A hit costs exactly two points")
	Input.action_press("move_right")
	Input.action_press("sprint")
	await frames(25)
	Input.action_press("crouch")
	await frames(6)
	check(p.state=="slide" and p.motion.action=="slide" and p.light_immune(),"Sprint into slide")
	Input.action_release("sprint")
	await frames(22)
	check(p.state=="crouch" and f.points==2 and not p.light_immune(),"Slide scoring and exit")
	Input.action_release("crouch")
	Input.action_release("move_right")
	await frames(10)
	p.traverse_to(p.position+Vector2(130,0),null,.2,40.,false,"Jump pad",p.position)
	await frames(20)
	check(f.points==4 and f.landing>0.,"Jump pad landing")
	p.abilities._blink([p.position+Vector2(110,0),null])
	check(f.points==5,"Blink")
	p.start_thrust(.3)
	p.position.x += 100
	await frames(23)
	check(f.points==6 and not p.light_immune(),"Thruster landing")
	p.phase_dash(1.)
	await frames(22)
	check(f.points==7,"Phase Dash counted once")
	p.on_round_start()
	check(f.points==0,"New round resets Flow")
	for id in run.CHARACTERS:
		run.character = id
		p.on_round_start()
		var speed: float = p._speed_mods(Vector2.ZERO)
		var power: float = p.weapon_damage_mult()
		var dmg: float = p.abilities.damage_for("repulsion")
		var cd: float = p.dash_cooldown_length()
		if id=="protagonist": p.ammo.pistol = 0
		if id=="highscore": p.trio.energy = 0.
		if id=="swarm": p.trio.flights[99] = 1.
		fill(f)
		check(is_equal_approx(p._speed_mods(Vector2.ZERO),speed*1.25),id+" speed")
		check(is_equal_approx(p.weapon_damage_mult(),power*1.3),id+" weapon")
		check(is_equal_approx(p.abilities.damage_for("repulsion"),dmg*1.3),id+" augment")
		check(is_equal_approx(p.dash_cooldown_length(),cd/1.5),id+" recharge")
		match id:
			"protagonist": check(p.ammo.pistol==p.mag_size("pistol"),"Magazine fill")
			"hotwire": check(p.trio.heat==10,"Overclock")
			"swarm": check(p.trio.flights.is_empty(),"Recall stingers")
			"highscore": check(p.trio.energy==p.trio.capacity(),"Restore energy")
		p.state = "slide"
		p._slide_dir = Vector2.RIGHT
		p.velocity = Vector2.RIGHT*300.
		p.update_animation(.06)
		check(p.motion.action=="slide" and p.motion.visible,id+" slide rig")
		await frames(2)
	var foe := Target.new()
	world.add_child(foe)
	foe.add_to_group("npc")
	foe.position = p.position+Vector2(68,0)
	p.start_dash(Vector2.RIGHT)
	await frames(15)
	check(foe.hits==[["flow_slash",36.]],"One slash per target per dash")
	p.flow_landing("Vault")
	check(foe.hits.size()==2 and foe.hits.back()[0]=="flow_wave","Shockwave impact")
	foe.height = 100.
	p.flow_landing("Drop")
	check(foe.hits.size()==2,"No cross-floor shockwaves")
	p.on_round_start()
	await frames(3)
	check(not p.hit_material.get_shader_parameter("flow"),"Overdrive shader released")
	world.queue_free()
	await frames(3)
	print("Neon Flow failures ",failed)
	quit(1 if failed else 0)
