extends "res://tests/sim/bot.gd"

var audit := {"foes":{}, "kills":{}, "credited":{}, "loss":{}, "sources":{}, "hits":{}, "casts":{}, "seen":{}, "opened":{}, "used":{}, "actions":[], "rounds":[], "outgoing":0., "killer":"Unknown", "cause":"Unknown", "spent":0}
var visited := {}
var tracked := {}
var run
var previous := -1
var station_time := 0.
var challenge := ""
var challenge_time := 0.
var chest_time := 0.

func record_cast(id):
	inc(audit.casts,id)

func inc(table: Dictionary,key,amount=1):
	table[key] = table.get(key,0)+amount

func label(actor):
	if is_instance_valid(actor):
		var title = actor.get("display_name")
		if title:
			return str(title)
		return str(actor.get_script().resource_path.get_file().get_basename()) if actor.get_script() else "Unknown"
	return "Unknown"

func _ready():
	super()
	audit.events = []
	audit.chests = []
	run = get_node("/root/Run")
	player.damage_source_recorded.connect(_loss)
	audit.shield_sources = {}
	audit.breaker_sources = {}
	audit.breaker_count = 0
	player.shield_absorbed.connect(func(amount, who): inc(audit.shield_sources,who,amount))
	player.circuit_breaker_triggered.connect(func(amount, who):
		inc(audit.breaker_sources,who,amount)
		audit.breaker_count += 1)
	player.damage_recorded.connect(func(amount): audit.outgoing += amount)
	player.kill_recorded.connect(_kill)
	get_tree().node_added.connect(_watch)
	for foe in get_tree().get_nodes_in_group("npc"):
		_watch(foe)

func _watch(actor):
	if actor.is_in_group("npc"):
		spawn(actor)
	elif actor.has_method("_on_eliminated"):
		actor.ready.connect(spawn.bind(actor),CONNECT_ONE_SHOT)

func spawn(actor):
	if not tracked.has(actor.get_instance_id()):
		tracked[actor.get_instance_id()] = true
		inc(audit.foes,label(actor))

func _kill(actor,info):
	inc(audit.kills,label(actor))
	if info.get("player",false):
		inc(audit.credited,label(actor))

func _loss(amount,kind,who):
	if not audit.has("by_kind"):
		audit.by_kind = {}
	if not audit.by_kind.has(kind):
		audit.by_kind[kind] = {}
	inc(audit.by_kind[kind],who,amount)
	inc(audit.loss,kind,amount)
	inc(audit.sources,who,amount)
	inc(audit.hits,who)
	if player.health <= 0:
		audit.killer = who
		audit.cause = kind

func _physics_process(delta):
	if run and is_instance_valid(player) and is_instance_valid(director):
		if previous != run.round_num and director.phase == director.Phase.FIGHT:
			previous = run.round_num
			audit.rounds.append({"r":previous,"t":run.combat_seconds,"hp":player.health,"kills":run.kills,"augs":run.augments.duplicate(),"chips":run.chips.duplicate(),"scrap":run.scrap})
			audit.rounds.back()["enemies"] = director.alive.size()
			for machine in director.stations.machines:
				if is_instance_valid(machine) and not machine.has_meta("counted"):
					machine.set_meta("counted",true)
					inc(audit.seen,machine.get_meta("station"))
		if not player.dead and not get_tree().paused:
			station_time -= delta
			var hub = director.stations
			if challenge != hub.encounter:
				if challenge != "":
					audit.events.append([previous,challenge,challenge_time,run.chips.size()])
				challenge = hub.encounter
				challenge_time = 0.
			if hub.encounter != "":
				challenge_time += delta
				if hub.guards.size():
					if player.weapon() == "":
						player.weapon_index = maxi(1,player.weapon_slots.find(get_meta("weapon","rifle")))
					_fight(delta)
				elif is_instance_valid(hub.zone):
					_set_fire(false)
					Input.action_release("aim")
					var inside: bool = ((player.global_position-hub.zone.global_position)*Vector2(1,2)).length() <= hub.ZONE_RADIUS
					_move(Vector2.ZERO if inside else _unstick(_path_dir(hub.zone.global_position,delta),delta))
				return
			if director.phase == director.Phase.CHEST and is_instance_valid(director.chest):
				chest_time += delta
				var diff = player.global_position-director.chest.global_position
				audit.last_chest = [previous,chest_time,(diff*Vector2(1,2)).length(),absf(player.height-director.chest.lift)]
				if chest_time <= delta or (chest_time < 3 and int(chest_time*4) != int((chest_time-delta)*4)):
					if not audit.has("approaches"):
						audit.approaches = []
					audit.approaches.append(audit.last_chest+[player.height,director.chest.lift,player.state,player._vaulting])
			elif chest_time > 0:
				audit.chests.append(audit.last_chest)
				chest_time = 0.
			if station_time <= 0 and not hub.machines.is_empty():
				station_time = .2
				var machine = hub.nearest()
				if machine and not visited.has(machine.get_instance_id()):
					var kind = machine.get_meta("station")
					if kind not in ["vault","beacon"] or director.phase == director.Phase.CHEST:
						visit(hub,machine,kind)
	super(delta)

func visit(hub,machine,kind):
	visited[machine.get_instance_id()] = true
	var money = run.scrap
	hub.open(machine)
	if not is_instance_valid(hub.menu):
		return
	inc(audit.opened,kind)
	var path := []
	for depth in 3:
		if not is_instance_valid(hub.menu):
			break
		var choices := []
		for option in hub.menu.options.get_children():
			if option is Button and not option.disabled and option.get_child(0).get_child(0).text != "Back":
				choices.append(option)
		if choices.is_empty():
			break
		var button = choices[rng.randi()%choices.size()]
		path.append(button.get_child(0).get_child(0).text)
		button.pressed.emit()
	var done: bool = machine.get_meta("spent",false) or (kind=="fence" and hub.menu==null) or (kind=="workbench" and money>run.scrap)
	if is_instance_valid(hub.menu):
		hub.close()
	if done:
		inc(audit.used,kind)
	audit.spent += maxi(0,money-run.scrap)
	audit.actions.append([run.round_num,kind,path,done,money-run.scrap])

