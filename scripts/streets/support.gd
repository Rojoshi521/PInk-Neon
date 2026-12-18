extends RefCounted
const Device = preload("res://scripts/streets/device.gd")
const Catalog = preload("res://scripts/run/difficulty.gd")
const Walkable = preload("res://scripts/walkable.gd")
var a
var patient: Node2D
var tether: Area2D
var dolls: Array[Area2D] = []
var memory := ""
var servant: Node2D
var lifetime := 0.
var from_scrap := Vector2.ZERO
var block_flash := 0.


func setup(actor):
	a = actor
	if a.kind=="undertaker" and not a.is_in_group("undertakers"):
		a.add_to_group("undertakers")
	if a.kind=="marionettist":
		for i in 2:
			var doll = Device.new()
			doll.index = i
			a.add_child(doll)
			dolls.append(doll)
		# Position both puppets before the first draw, including paused previews.
		maintain(0.)


func maintain(dt: float):
	block_flash = maxf(0.,block_flash-dt)
	if is_instance_valid(servant):
		lifetime -= dt
		if lifetime<=0. or servant.dead:
			servant.queue_free()
			servant = null
	for doll in dolls:
		if not is_instance_valid(doll): continue
		doll.age += dt
		var side := -1. if doll.index==0 else 1.
		var offset := Vector2(106.*side,16.)
		if a.action=="active" and doll.index==0:
			offset = offset.lerp(a.mark-a.global_position,sin(PI*minf(1.,a.elapsed/.78)))
		doll.position = offset
		doll.lift = a.height+52.+sin(doll.age*5.+side)*9.
		doll.queue_redraw()


func remember(npc):
	if a.dead or npc.is_elite or npc.get_parent()!=a.get_parent() or npc.has_meta("borrowed"):
		return
	if a.global_position.distance_to(npc.global_position)>760.: return
	if npc.scene_file_path in Catalog.ENEMY_SCENES.values():
		memory = npc.scene_file_path


func summon():
	if is_instance_valid(servant) or a.confuse_timer>0: return
	var spirit: bool = a.kind=="undertaker"
	var path := memory if spirit else "res://scenes/characters/guard_h1.tscn"
	if path.is_empty(): return
	# Same walkable floor and a clear path from the caster. Never spawn an
	# independent wave member, recurse into elite summons or award extra loot.
	for angle in [.95,-.95,1.7,-1.7,PI]:
		var offset: Vector2 = a.aim.rotated(angle)*Vector2(139,95)
		var p: Vector2 = a.global_position+offset
		if a.test_move(a.global_transform,offset) or p.distance_to(a.player.global_position)<100.: continue
		var level := Walkable.level_height(a.get_tree(),p,a.on_piece)
		if absf(level[0]-a.height)>8. or level[1]!=a.on_piece: continue
		servant = load(path).instantiate()
		servant.position = a.get_parent().to_local(p)
		servant.on_piece = a.on_piece
		servant.player = a.player
		servant.respawn_time = 0.
		servant.set_meta("borrowed",true)
		servant.max_health *= Run.enemy_health_mult()*(.45 if spirit else .65)
		servant.display_name = ("Echo · " if spirit else "Portal · ")+servant.display_name
		a.get_parent().add_child(servant)
		servant.modulate = Color(.33,1.,.97,.68) if spirit else Color(.71,.92,1.)
		servant._spot_player()
		lifetime = 6. if spirit else 8.
		if spirit: memory = ""
		return


func find_patient():
	patient = null
	if a.confuse_timer>0: return
	var best := .98
	for friend in a.get_tree().get_nodes_in_group("npc"):
		if friend==a or friend.get_parent()!=a.get_parent() or friend.dead or friend.get("kind")=="paramedic" or friend.has_meta("borrowed"): continue
		if friend.get("boss_id")!=null or friend.get("max_health")==null: continue
		var fraction: float = friend.health/friend.max_health
		if fraction>=best or not can_link(friend): continue
		patient = friend
		best = fraction


func can_link(friend) -> bool:
	return is_instance_valid(friend) and not friend.dead and absf(friend.height-a.height)<38. and a.global_position.distance_to(friend.global_position)<=420. and a.clear_path(friend.global_position,friend)


func start_link() -> bool:
	if not can_link(patient): return false
	tether = Device.new()
	tether.link = true
	a.add_child(tether)
	heal(0.)
	return true


func heal(dt: float):
	if not is_instance_valid(tether) or tether.is_queued_for_deletion(): return
	if not can_link(patient) or a.confuse_timer>0:
		tether.queue_free()
		return
	tether.connect_to(a.global_position,patient.global_position,a.height,dt)
	patient.health = minf(patient.max_health,patient.health+dt*22.)
	patient.nameplate.health = patient.health


func levy():
	if a.has_meta("borrowed") or a.bonus_scrap>=15: return
	for loot in a.get_tree().get_nodes_in_group("scrap_stack"):
		if loot.get_parent()!=a.get_parent() or loot.is_queued_for_deletion() or loot.is_in_group("train_cargo"): continue
		if absf(loot.lift-a.height)>24. or a.global_position.distance_to(loot.global_position)>370.: continue
		if not a.clear_path(loot.global_position): continue
		var amount := mini(5,loot.value)
		from_scrap = loot.global_position
		loot.value -= amount
		if loot.value<=0: loot.queue_free()
		a.bonus_scrap += amount # Returned by ScrapPickup.drop_for even when economy is off.
		a.armor = .02*a.bonus_scrap
		a._say("SCRAP ARMOR","orange")
		return


func finish():
	if is_instance_valid(tether): tether.queue_free()
	tether = null
	patient = null


func cleanup():
	if is_instance_valid(servant): servant.queue_free()
	servant = null
	memory = ""
	for doll in dolls:
		if is_instance_valid(doll): doll.queue_free()
	dolls.clear()
	if a.kind=="tax_collector": a.armor = 0.
