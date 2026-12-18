extends SceneTree
const Rules = preload("res://scripts/map/mutations.gd")
const Builder = preload("res://scripts/map/piece_builder.gd")
const Planner = preload("res://scripts/map/terrain_layout.gd")
const GRID := [
	["flood","charged","frozen","burning"],
	["quarantine","infested","moon","spectral"],
	["military","gold","time","blackout"],
	["zero","gravity","glitch","abandoned"]]
var failures := 0
var checks := 0
var nodes := {}
var sites := {}


func _initialize():
	call_deferred("_run")


func check(ok: bool, note: String):
	checks += 1
	if not ok:
		failures += 1
		push_error(note)


func block(id: String,site: Vector2i) -> Dictionary:
	var card := Builder.from_cell(Builder.CellDB.get_cell("street/0000"))
	card.merge({"location":"Street","rarity":"Common","site":site,"seed":432,"unlocks":[],"potential":[],"chains":{}})
	if id:
		card.mutation = id
		Rules.resolve({},card)
	return card


func rules():
	var counts := [0,0,0,0,0]
	for i in 100: counts[Rules.tier(i)] += 1
	check(counts==[45,30,17,7,1],"Tier distribution")
	check([1,5,6,10,11,20,21,30,31,40,41,49].map(Rules.chance)==[0,0,5,5,8,8,12,12,15,15,20,20],"Round schedule")
	check(Rules.DATA.size()==16 and Rules.LINKS.size()==8,"Catalogue")
	for key in Rules.LINKS:
		var row: Array = Rules.LINKS[key]
		check(Rules.link(row[1],row[2])==key and Rules.link(row[2],row[1])==key,key)
		var card := block(row[1],Vector2i.RIGHT)
		var other := block(row[2],Vector2i.ZERO)
		Rules.resolve({Vector2i.ZERO:other},card)
		check(card.mutation_links.get(Vector2i.ZERO)==key,"Connection "+key)
		other = Builder.from_cell(Builder.CellDB.get_cell("street/district2_2222"))
		other.mutation = row[2]
		Rules.resolve({Vector2i.ZERO:other},card)
		check(not card.mutation_links,"Disconnected "+key)
	var total := 0
	for i in 400:
		var a := block("",Vector2i.RIGHT)
		var b := a.duplicate(true)
		b.rarity = "Legendary"
		var safe := block("",Vector2i.UP)
		safe.kind = "Sanctuary"
		Rules.deal({},{a.site:[a],safe.site:[safe]},41,i,{})
		Rules.deal({},{b.site:[b]},41,i,{})
		check(a.get("mutation")==b.get("mutation") and b.rarity=="Legendary" and not safe.has("mutation"),"Consistent offer")
		if a.has("mutation"): total += 1
	check(total>45 and total<115,"Seeded independent roll count %d" % total)
	var missing := {}
	var scarce := {}
	for cell in Builder.CellDB.all_cells():
		if cell.get("handmade",false): continue
		var sample := Builder.from_cell(cell)
		sample.merge({"site":Vector2i.DOWN,"seed":623,"rarity":"Rare","location":"Street","mutation":"burning"})
		Planner.new().preview(sample,532)
		if sample.get("mutation_props",[]).size()<3: missing[cell.id] = true
		if sample.terrain_plan.filter(func(t):return t.has("mutation")).size()<4: scarce[cell.id] = true
	print("Library ",Builder.CellDB.all_cells().size()," missing props ",missing.size()," small patches ",scarce.size())
	check(not missing,"Props on all standard cells")
	for id in Rules.DATA:
		var card := block(id,Vector2i.RIGHT)
		Planner.new().preview(card,733)
		check(card.mutation_props.size()==Rules.DATA[id][5].size(),"Props "+id)
		for prop in card.mutation_props:
			check(not Builder.in_lane(prop[1]-card.site*7),"Lane "+id)
		for t in card.terrain_plan:
			if t.has("mutation"): check(not Builder.in_lane(t.key-card.site*7),"Tile "+id)
	return true


func build(d):
	for y in 4:
		for x in 4:
			var id: String = GRID[y][x]
			var at := Vector2i(x+1,y)
			var card := block(id,at)
			Rules.resolve(d.layout.pieces,card)
			d.terrain.generator.preview(card,d.rng.seed)
			d._attach(card,at,y==3 and x==3)
			sites[id] = at
			nodes[id] = d.last_piece
			var z: Dictionary = d.mutations.zones[at]
			check(z.props.size()==card.mutation_props.size() and not z.props.is_empty(),"Placement "+id)
			for obj in z.props: check(d.mutations.at(obj.pos).id==id,"World coordinates "+id)
	await d._rebake_nav()
	check(d.mutations.zones.size()==16 and d.mutations.pairs.size()==8,"All connected pairs")
	for link in Rules.LINKS:
		check(d.mutations.pairs.any(func(pair):return pair.key==link and link in pair.a.links and link in pair.b.links),"Pair "+link)
	return true


func start(d,id: String):
	for n in d.alive:
		if is_instance_valid(n): n.queue_free()
	d.alive.clear()
	d.newest = sites[id]
	d.last_piece = nodes[id]
	d.wave_sites = [d.newest]
	d._relocate(d.mutations.zones[d.newest].center)
	d._start_round()
	for n in d.alive: n.set_physics_process(false)


func live(d,run):
	var m = d.mutations
	var p = d._player()
	run.round_num = 7
	for id in sites:
		start(d,id)
		while d.phase!=d.Phase.FIGHT: await physics_frame
		var z: Dictionary = m.current
		check(z.id==id and z.active,"Start "+id)
		check(not d.alive.is_empty(),"Wave "+id)
		var enemy = d.alive.front()
		var first: Dictionary = z.props[0]
		var shot := {"direction":Vector2.DOWN,"height":z.lift+45.,"height_rate":0.,"rotation":0.,"shot_id":14,"damage":250.}
		var count: int = d.alive.size()
		match id:
			"blackout":
				check(z.lamps.size()>0 and z.lamps[0].mutation_dark,"Blackout power")
			"infested": check(enemy.get_meta("roster_id")=="ferret","Mutant wave")
			"zero": check(z.has("guardian") and z.guardian.display_name=="Zero Guardian","Anomaly guardian")
			"moon": check(enemy.mutation_haste>1.,"Blood Moon haste")
			"military","quarantine":
				p.global_position = first.pos
				p.statuses.poison = 5.
				m._encounter(z,p,1.3)
				if id=="military": check(first.friendly and enemy.has_meta("plating"),"Hacking")
				else: check(not p.statuses.has("poison") and p.decontaminated>0.,"Wash")
				p.statuses.erase("poison")
			"time": check(m.projectile(shot,m.Art.pocket(z,0),.05,true)<.4,"Time pocket")
			"gravity":
				m.projectile(shot,z.center+Vector2(120,0),.05,false)
				check(shot.direction.x!=0.,"Curved fire")
			"spectral":
				m._encounter(z,p,.12)
				check(enemy.spectral_phase,"Phasing")
				m.lamp_down(z.center,z.lift,"pink")
				check(z.effects.any(func(fx):return fx.kind=="ghostlight"),"Ghost light")
		for i in 57: m._physics_process(.072)
		match id:
			"flood": check(z.effects.any(func(fx):return fx.kind=="lightning") or m.pairs[0].side,"Thunder Basin")
			"frozen","burning": check(m.hides(z.center,z.lift),"Steam cover")
			"infested","abandoned": check(d.alive.size()>count,"Reinforcement "+id)
			"glitch":
				check(not m.followers.is_empty(),"Enemy echo")
				check(p.breach_ready,"Reality Breach")
				enemy.health = 400.
				enemy.hit(10.,enemy.global_position,Vector2.ZERO,{"player":true,"kind":"bullet"})
				check(m.echoes.size()==1,"Echo queued")
				var saved: float = enemy.health
				m._physics_process(.21)
				check(not m.echoes and enemy.health<saved,"Echo hit")
			"blackout":
				enemy.global_position = p.global_position+Vector2(60,0)
				enemy.height = p.height
				enemy.health = 400.
				var ghost: Dictionary = m.pairs.filter(func(pair):return pair.key=="ghost").front()
				m._link(ghost,p)
				check(enemy.health<400.,"Ghost Town ally")
			"gold": check(z.props.any(func(o):return o.kind=="vault"),"Fort Knox")
		if id in ["infested","gravity","gold","moon"]:
			enemy.global_position = z.center
			enemy.dead = true
			m.down(enemy)
			enemy.dead = false
			match id:
				"moon","infested":
					check(z.effects.any(func(fx):return fx.kind=="heal"),"Kill heal "+id)
					if id=="infested": check(enemy.get_meta("mutant_bonus",0)==10,"Ground Zero bonus")
				"gravity":
					check(d.terrain.reactions.fields.any(func(f):return f.kind=="well" and f.pos==z.center),"Event Horizon singularity")
				"gold": check(enemy.get_meta("mutant_bonus",0)==5,"Initial Gold Rush")
		for obj in z.props:
			if not m.HP.has(obj.kind) or obj.friendly: continue
			var before: int = run.scrap
			var aim: Vector3 = m.aim(obj.pos-Vector2.DOWN*(z.lift+55.))
			check(aim.is_finite() and is_equal_approx(aim.y+aim.z,obj.pos.y),"Aim "+obj.kind)
			if obj.kind=="crate":
				m.area_damage(obj.pos,z.lift,78.,45.)
			else:
				m.shot(shot,obj.pos-Vector2(15,0),obj.pos,z.lift+45.)
			check(obj.gone,"Destructible "+obj.kind)
			if obj.kind=="nest": check(z.effects.any(func(fx):return fx.kind=="heal"),"Crimson Hive")
			if obj.kind=="vault": check(run.scrap==before+65,"Treasury payment")
		if id=="blackout": check(z.lamps.all(func(l):return not l.mutation_dark),"Generators restored")
		var cash: int = run.scrap
		m.finish()
		check(run.mutation_perks.has(id) and not z.active and z.paid,"Clear "+id)
		if id=="abandoned": check(run.scrap-cash>=30 and run.scrap-cash<=60,"Cache payment")
		if id=="zero": check(run.scrap==cash+75,"Guardian cash")
		if id=="gold":
			enemy.remove_meta("mutant_bonus")
			enemy.dead = true
			m.down(enemy)
			enemy.dead = false
			check(enemy.get_meta("mutation_scrap",0)==2 and not enemy.has_meta("mutant_bonus"),"Double Scrap after clear")
		if id in ["glitch","zero"]:
			check(m.pending==id,"Pending "+id)
			m.claim()
			check(d.picker!=null,"Choose "+id)
			d.picker.choose(0)
			check(not d.picker and not m.pending,"Finish "+id)
			if id=="zero": check(run.gold.size()==1,"Legendary installed")
		cash = run.scrap
		m.finish()
		check(run.scrap==cash and not m.pending,"No duplicate pay "+id)
		await process_frame
	check(run.mutation_perks.size()==16,"All rewards")
	var repeat: Dictionary = m.zones[sites.frozen]
	repeat.paid = false
	m.current = repeat
	var old: int = run.scrap
	m.finish()
	check(run.scrap==old+20 and "20" in Rules.reward("frozen",run.mutation_perks),"Repeat protection")
	# A bonus choice must leave the ordinary even-round chest intact.
	run.round_num = 8
	m.pending = "glitch"
	d.chest_opened()
	var extra = d.picker
	check(extra.heading.begins_with("GLITCHED") and extra.choices.size()+int(extra.gold_id!="")==3,"Bonus picker")
	extra.choose(0)
	check(d.picker!=null and d.picker!=extra and d.picker.heading.is_empty(),"Normal chest after bonus")
	d.picker.queue_free()
	d.picker = null
	paused = false
	return true


func _run():
	check(rules()==true,"Complete rules")
	root.get_node("MenuAudio").silent_simulation = true
	var run = root.get_node("Run")
	run.new_run("protagonist")
	run.loadout_done = true
	var scene = load("res://scenes/levels/cell_run.tscn").instantiate()
	var d = scene.get_node("CellDirector")
	d.map_seed = 1716548671
	d.event_chance = 0.
	d.rival_chance = 0.
	root.add_child(scene)
	current_scene = scene
	while d.phase!=d.Phase.FIGHT: await physics_frame
	d._player().invulnerable = 9999.
	check((await build(d))==true,"Complete build")
	if "--preview" in OS.get_cmdline_user_args():
		await preview(d)
	else:
		check((await live(d,run))==true,"Complete encounters")
	scene.queue_free()
	for i in 8: await process_frame
	run.new_run("protagonist")
	check(run.mutation_perks.is_empty(),"New run reset")
	print("Mutation checks ",checks,", failures ",failures)
	quit(int(failures>0))


func capture(name: String):
	for i in 8: await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://tests/results/mutation_"+name+".png")


func preview(d):
	var art = d.mutations.Art
	start(d,"charged")
	var camera = d._player().get_node("Camera2D")
	camera.set_process(false)
	camera.set_physics_process(false)
	camera.global_position = d.mutations.current.center-Vector2(0,81)
	camera.zoom = Vector2.ONE*.64
	camera.reset_smoothing()
	for i in 158: await physics_frame
	await capture("street")
	var pp = d.PiecePicker.new()
	pp.mini = d.get_parent().get_node("HUD/Minimap")
	pp.generator = d.terrain.generator
	pp.map_seed = d.rng.seed
	for at in d.layout.pieces:
		pp.existing[at] = Builder.levels(d.layout.pieces[at])
		pp.locations[at] = "Street"
	pp.player_site = d.newest
	pp.sites = d.layout.site_offers(d.rng,d.newest,"")
	d.Bonuses.deal(d.layout.pieces,pp.sites,d.city_perks,d.combo_counts)
	var chosen := Vector2i(1,-1)
	var offer: Dictionary = pp.sites[chosen][0]
	offer.mutation = "charged"
	offer.rarity = "Legendary"
	Rules.resolve(d.layout.pieces,offer)
	d.add_child(pp)
	pp.select_site(chosen)
	await capture("picker")
	pp.inspect(0)
	await capture("inspector")
	var canvas := SubViewport.new()
	canvas.size = Vector2i(1920,1480)
	canvas.world_2d = World2D.new()
	canvas.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	canvas.process_mode = Node.PROCESS_MODE_ALWAYS
	var sheet := Node2D.new()
	canvas.add_child(sheet)
	var previews := []
	for id in Rules.DATA:
		var card: Dictionary = d.layout.pieces[sites[id]]
		var vp = d.PiecePicker._picture(card)
		canvas.add_child(vp)
		previews.append(vp)
	sheet.draw.connect(func():
		var font := ThemeDB.fallback_font
		sheet.draw_rect(Rect2(0,0,1920,1480),Color("0b0915"))
		for i in 16:
			var id: String = Rules.DATA.keys()[i]
			var info: Array = Rules.DATA[id]
			var pos := Vector2(480*(i%4)+10,370*(i/4)+10)
			var col := Rules.tint(id)
			sheet.draw_rect(Rect2(pos,Vector2(460,350)),Color("181329").lerp(col,.04))
			sheet.draw_rect(Rect2(pos,Vector2(460,4)),col)
			sheet.draw_string(font,pos+Vector2(19,42),info[0].to_upper(),HORIZONTAL_ALIGNMENT_LEFT,385,25,Color.WHITE)
			sheet.draw_string(font,pos+Vector2(19,69),Rules.grade(id).to_upper(),HORIZONTAL_ALIGNMENT_LEFT,265,16,col)
			sheet.draw_texture_rect(previews[i].get_texture(),Rect2(pos+Vector2(32,16),Vector2(396,338)),false)
			art.pose(sheet,info[5][0],pos+Vector2(397,101),.7,.54))
	root.add_child(canvas)
	for i in 10: await process_frame
	await RenderingServer.frame_post_draw
	canvas.get_texture().get_image().save_png("res://tests/results/mutation_gallery.png")
	sheet.hide()
	canvas.size = Vector2i(1760,980)
	var links := Node2D.new()
	canvas.add_child(links)
	links.draw.connect(func():
		var font := ThemeDB.fallback_font
		links.draw_rect(Rect2(0,0,1760,980),Color("0b0915"))
		for i in 8:
			var key: String = Rules.LINKS.keys()[i]
			var pair: Array = Rules.LINKS[key]
			var pos := Vector2(880*(i%2)+10,245*(i/2)+10)
			var col := Color(pair[4])
			links.draw_rect(Rect2(pos,Vector2(860,225)),Color("181329").lerp(col,.045))
			links.draw_rect(Rect2(pos,Vector2(5,225)),col)
			links.draw_string(font,pos+Vector2(30,53),pair[0].to_upper(),HORIZONTAL_ALIGNMENT_LEFT,540,32,col)
			links.draw_string(font,pos+Vector2(30,97),Rules.DATA[pair[1]][0]+"   +   "+Rules.DATA[pair[2]][0],HORIZONTAL_ALIGNMENT_LEFT,566,24,Color.WHITE)
			links.draw_multiline_string(font,pos+Vector2(30,151),pair[3],HORIZONTAL_ALIGNMENT_LEFT,520,22,2,Color("dad3ee"))
			art.pose(links,Rules.DATA[pair[1]][5][0],pos+Vector2(622,128),.46,.68)
			art.pose(links,Rules.DATA[pair[2]][5][0],pos+Vector2(776,128),.68,.68)
			art.emblem(links,pos+Vector2(700,163),key,.66,.8))
	for i in 4: await process_frame
	await RenderingServer.frame_post_draw
	canvas.get_texture().get_image().save_png("res://tests/results/mutation_pairs.png")
	canvas.queue_free()
	pp.queue_free()
	paused = false
	for i in 10: await process_frame
