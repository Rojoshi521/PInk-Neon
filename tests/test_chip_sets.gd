extends SceneTree
## Live acquisition, overlap, player hooks, world objects, rewards and round resets.
var run
var s
var p
var failures := 0
var checks := 0
var completed := []


func _initialize():
	call_deferred("_run")


func check(ok: bool,note: String):
	checks += 1
	if not ok:
		failures += 1
		push_error(note)


func install(numbers: Array,hero := "protagonist"):
	run.new_run(hero)
	run.loadout_done = true
	var ids := []
	for n in numbers:
		for id in run.Sets.ALL[n][1]:
			if id not in ids: ids.append(id)
	run.add_chips(ids)


func recipes():
	check(run.Sets.ALL.size()==36,"36 recipes")
	for n in range(1,37):
		var ids: Array = run.Sets.ALL[n][1]
		check(ids.size()==3 and ids[0]!=ids[1] and ids[1]!=ids[2] and ids[0]!=ids[2],"Unique recipe %s"%n)
		for id in ids: check(not run.ChipDB.get_chip(id).is_empty(),"Real chip "+id)
		for offset in 3:
			run.new_run()
			completed.clear()
			run.add_chip(ids[offset])
			check(not run.chip_set(n,2),"Solo %s"%n)
			run.add_chip(ids[(offset+1)%3])
			var last: String = ids[(offset+2)%3]
			check(run.chip_set(n,2) and not run.chip_set(n) and last in run.set_missing,"Pair %s"%n)
			run.add_chip(last)
			check(run.chip_set(n) and completed.count(n)==1,"Completion %s"%n)
			run._rebuild()
			check(completed.count(n)==1,"Single signal %s"%n)
			check(run.exchange_chips([last]) and not run.chip_set(n) and run.chip_set(n,2),"Sale %s"%n)
	install([1,11])
	run.add_chip("nightcrawler")
	check(run.exchange_chips(["nightcrawler"]) and run.chip_set(1) and run.chip_set(11),"Spare copy")
	check(run.exchange_chips(["nightcrawler"]) and not run.chip_set(1) and not run.chip_set(11),"Overlapping sets")
	return true


func have(n: int) -> bool:
	return s.fields.any(func(f): return f.num==n and not f.has("wave"))


func gameplay(d):
	var n = d.alive[0]
	n.global_position = p.global_position+Vector2.RIGHT*230.
	n.height = p.height
	n.health = 100000.
	n.max_health = n.health
	n.set_physics_process(false)
	install([1,9,13,25,26,34])
	var lamps := get_nodes_in_group("light_fixture")
	var lamp = lamps[0]
	var lamp2 = lamps[1]
	lamp.colour = "green"
	lamp2.colour = "red"
	p.exposure = 50.
	s.light_entered(lamp,3.1)
	s.light_entered(lamp2,.1)
	s.light_exit()
	s.destroyed(lamp)
	check(is_equal_approx(p.exposure,40.) and s.infusion=="red","Color transition")
	for i in [9,13,26,34]: check(have(i),"Light field %d"%i)
	check(s.speed()>1.,"Blackout speed")
	var wall: Dictionary = s.fields.filter(func(f):return f.num==26)[0]
	var cross: Vector2 = (wall.b-wall.pos).normalized().orthogonal()*40.
	check(s.projectile({"height":p.height+90.},p.global_position-cross,p.global_position+cross)==0.,"Hardlight intercept")
	for hue in s.ELEMENTS:
		s.damage_dealt(n,12.,{"weapon":"rifle","infusion":hue})
	check(s.echoes.size()==1 and s.victims[n].size()==2 and n.frozen_time>0.,"Rainbow echo, burn, venom and ice")
	n.frozen_time = 0.
	n.set_meta("blind_until",s.time+3.)
	n.set_meta("blind_crit",true)
	var info := {"weapon":"pistol"}
	check(s.outgoing(n,10.,info)>10. and info.crit and not n.get_meta("blind_crit"),"One guaranteed blind crit")
	s._tick_fields()
	run.exchange_chips(["afterglow"])
	check(not have(26) and not have(34),"Field cleanup on exchange")
	install([2,5,8,11,17,18,27,32,33])
	p.in_light = false
	p.shield = 0.
	s.broken()
	s.dash()
	s.dashed(n)
	check(have(5) and have(11) and have(32) and s.dash_steal==4 and n in s.marked,"Dash through enemy")
	s.motion(3.1,true,Vector2.LEFT)
	check(s.supersonic and have(18),"Sprint and retreat")
	s.motion(.1,false,Vector2.ZERO)
	check(not s.supersonic,"Stopped sprint")
	p.flow.reset()
	p.dash_charges = 0
	p.flow.finish("Dash")
	p.flow.finish("Slide")
	p.flow.finish("Wall run")
	check(s.extra_area and p.dash_charges==1 and p.shield>0.,"Three different moves")
	check(s.outgoing(n,100.,{"dash":true})==125.,"Dash boost")
	s.charge_terrain()
	install([3,21,22,29,30])
	p.shield = 0.
	p.health = p.max_health
	var bullet = load("res://scripts/effects/bullet.gd").new()
	bullet.height = p.height+90.
	bullet.info = {"attacker":n}
	p.get_parent().add_child(bullet)
	bullet.global_position = p.global_position+Vector2(129.,-bullet.height)
	p.heal(200.)
	check(s.bank>0. and p.shield==p.max_shield(),"Overflow and shield conversion")
	check(bullet.is_queued_for_deletion() and s.active("reflect"),"Full recharge returns bullets")
	p.health = p.max_health*.1
	s.hit_health()
	check(s.bank==0. and p.health>p.max_health*.25,"Bank withdrawal")
	s.absorb(51.)
	check(have(30),"Shoulder cannon")
	p.velocity = Vector2.ZERO
	s._physics_process(2.1)
	check(s.plates.size()==3 and not have(30),"Fortress and shell impact")
	var shot := {"height":p.height+90.,"damage":65.}
	var at: Vector2 = p.global_position
	check(s.projectile(shot,at+Vector2.RIGHT*205.,at+Vector2.RIGHT*155.)==0.,"Blocked bullet")
	check(s.projectile(shot,at+Vector2.RIGHT*205.,at+Vector2.RIGHT*155.)==1.,"Broken plate")
	install([4,7,12,15,16,23,24,31])
	p.flow.finish("Zip line")
	check(s.ready_rail,"Rail primed")
	p._spawn_bullet(Vector2.RIGHT,p.weapon_stats.pistol,1.,at,90.,0.)
	check(not s.ready_rail,"Rail consumed")
	for i in 5: s.fired(Vector2.RIGHT,30.)
	s.reload_done()
	check(s.shots==5 and have(16) and s.rate()>1.,"Fifth shot and reload")
	s.weak[n] = Vector2(5,-70)
	check(s.outgoing(n,100.,{"weapon":"pistol","set_aim":s.weak_point(n)})>=300.,"Weak point")
	s.damage_dealt(n,10.,{"weapon":"pistol","crit":true})
	check(s.crit_bonus()>=.03,"Bleeding target")
	p.flow._change(10)
	n.is_elite = true
	for i in 10: s.killed(n,{"player":true})
	check(s.heat==6 and have(23) and have(24),"Adrenaline, snacks and elite cores")
	for k in 4:
		s.collect({"num":24,"value":k})
		s.collect({"num":23,"value":k})
	check(s.cores.keys()==[2,3] and s.active("snack0") and s.active("snack3"),"Pickup buffs and two-core cap")
	s.wounded()
	check(s.heat==0,"Hit clears stacks")
	install([6,19,20,28])
	p.abilities.slots[0] = "repulsion"
	for i in 3:
		p.abilities.charges[0] = 1
		p.abilities.use(0)
	check(have(6) and have(19) and have(28) and s.last_spell=="repulsion","Actual augment inputs")
	check(s.projectile(shot,at,at+Vector2.RIGHT)==.3,"Time bubble")
	s._physics_process(8.2)
	check(s.active("ai") and s.loops==3,"Drone casts do not recurse")
	for hero in run.Sets.SIGNATURE:
		install([14],hero)
		p.on_round_start()
		check(s.signature==hero and p.flow.rank==1,"Signature "+hero)
		if hero=="volt":
			for i in 3:
				s.dash()
				s.dodge()
				s.dodge()
			check(s.blades>s.time,"Blade storm")
		if hero=="photographer":
			s.photo(n)
			check(have(14),"Long exposure")
		s.fired(Vector2.RIGHT,15.)
		s.helpers()
		s._tick_fields()
	install([10,35,36])
	check(is_equal_approx(s.reaction_mult(),1.) and is_equal_approx(s.reaction_mult(),1.15),"Escalating blasts")
	check(s.fatal() and p.health==1.,"Death Wish")
	for i in 5: s.killed(n,{"player":true})
	check(not s.fatal() and s.stand==0. and is_equal_approx(p.health,.35*p.max_health),"Once per run")
	run.round_num = run.hunt_due
	var roster := []
	s.prepare_hunt(roster,"gridlock")
	check(not roster,"Skip event bosses")
	s.prepare_hunt(roster,"")
	check(roster==["bounty_hunter"],"Scheduled hunter")
	d._spawn_wave(roster)
	check(is_instance_valid(s.hunter) and d.alive.has(s.hunter),"Hunter on wave roster")
	s.hunter_clock = s.time
	s.hunt_tick()
	var cash: int = run.scrap
	s.hunter.hit(999999.,s.hunter.global_position,Vector2.RIGHT,{"player":true})
	check(run.hunter_wins==1 and run.hunt_due==run.round_num+5 and run.scrap>=cash+30 and s.bounty=="rare","Hunter killed and reward queued")
	await s.claim(d)
	check(s.bounty=="","Hunter reward delivered")
	s.hunter_down()
	check(run.equipment_level==2 and s.bounty=="","Second hunt upgrades equipment")
	s.hunter_down()
	check(s.bounty=="gold","Third hunt awards legendary")
	cash = run.scrap
	s.hunter_down()
	check(s.bounty=="gold" and run.scrap==cash+100,"Later legendary and Scrap")
	install([35])
	p.health = 2.
	p._lose_health(9.,at,true,"bullet")
	check(s.stand>0. and not p.dead,"Death Wish through actual damage path")
	n.set_meta("roster_id","gridlock")
	s.damage_dealt(n,n.max_health*.1,{"player":true})
	check(not s.stand and p.health>1.,"Boss damage restores rider")
	n.set_meta("roster_id","h1")
	install(range(1,37))
	check(s.counts.size()==36 and s.full(36) and not run.death_wish_used,"Full library and reset")
	s.begin_round()
	d.unlocks.set_process(false)
	for i in 6: s.fired(Vector2.RIGHT,1.)
	s.broken()
	s.dash()
	s.reload_done()
	s.augment("repulsion")
	s._physics_process(.1)
	for i in 45: await physics_frame
	s.finish_round()
	check(not s.fields and not s.plates and not s.cores,"Round cleanup")
	return true


func capture(file: String):
	for i in 4: await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://tests/results/sets_"+file+".png")


func preview(d):
	install([1,11,13,14])
	run.add_chips(["impact_dash","chain_reaction","dash"])
	d.unlocks.set_process(false)
	s.hud.reset()
	var layer := CanvasLayer.new()
	layer.layer = 24
	d.add_child(layer)
	var guide = load("res://scripts/run/mechanics_guide.gd").new()
	guide.live = true
	layer.add_child(guide)
	guide._switch(11)
	await capture("guide")
	layer.queue_free()
	var picker = load("res://scripts/run/chip_picker.gd").new()
	picker.choices = ["expansion","double_step","barrier"]
	d.add_child(picker)
	picker._cards[0].hover = true
	for i in 36: await process_frame
	await capture("cards")
	picker.queue_free()
	paused = false
	run.add_chip("expansion")
	d.unlocks.set_process(false)
	for i in 49: await process_frame
	await capture("complete")
	install([5,9,13,19,20,21,26,34,35])
	d.unlocks.set_process(false)
	s.hud.reset()
	s.broken()
	s.field(9,p.global_position+Vector2(425,40),p.height,8.,232.)
	s.field(34,p.global_position+Vector2(-310,30),p.height,12.,85.).hue = "green"
	s.field(19,p.global_position+Vector2(-425,-125),p.height,5.,295.)
	p.velocity = Vector2.ZERO
	s._physics_process(2.1)
	await capture("world")
	s.fatal()
	await capture("stand")
	return true


func _run():
	run = root.get_node("Run")
	root.get_node("MenuAudio").silent_simulation = true
	run.set_completed.connect(func(n): completed.append(n))
	check(recipes()==true,"Recipe test completed")
	install([])
	var scene = load("res://scenes/levels/cell_run.tscn").instantiate()
	var d = scene.get_node("CellDirector")
	d.map_seed = 1716548671
	d.event_chance = 0.
	d.rival_chance = 0.
	root.add_child(scene)
	current_scene = scene
	while d.phase!=d.Phase.FIGHT: await physics_frame
	p = d._player()
	p.invulnerable = 9999.
	s = p.sets
	if "--preview" in OS.get_cmdline_user_args():
		await preview(d)
	else:
		check((await gameplay(d))==true,"Gameplay test completed")
	run.new_run("protagonist")
	check(not s.enabled and not s.fields and not s.counts and not run.hunt_due,"Fresh run")
	scene.queue_free()
	for i in 8: await process_frame
	print("Chip set checks ",checks,", failures ",failures)
	quit(int(failures>0))
