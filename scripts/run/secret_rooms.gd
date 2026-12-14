extends Node
const CB = preload("res://scripts/map/cell_builder.gd")
const Marker = preload("res://scripts/run/secret_marker.gd")
const Interior = preload("res://scripts/run/secret_interior.gd")
const ROOMS := {
	"den":["Smuggler's Den",Color("ffab47"),"//","chest","stack","cargo","Break the cracked panel","25 Scrap and two chip picks"],
	"arcade":["Abandoned Arcade",Color("ac8aff"),"A","arcade","station_slots","holo","Activate the flickering cabinet","Time three hits for prizes"],
	"clinic":["Underground Clinic",Color("54ffc2"),"+","clinic","dispenser","chemical","Follow the blinking cross","Full health and +25 max HP this run"],
	"server":["Server Room",Color("54dbff"),"01","server","grid","relay","Disable all lights on this piece","Upgrade one augment for free"],
	"armory":["Corporate Armory",Color("ff716a"),"ID","station_workbench","security","lockers","Find the security keycard nearby","One free equipment level"],
	"market":["The Black Market",Color("d19bff"),"$","station_fence","booth","cash","Enter the alley during Blackout","Corrupted chips for 8 Scrap each"],
	"roof":["Rooftop Sanctuary",Color("ff73bc"),"^","sakura","noodles","sakura","Reach the elevated platform","Choose one of three pink chips"],
	"cache":["The Golden Cache",Color("ffdb60"),"03","station_vault","chest","chip","Find three access codes nearby","Choose one legendary chip"]
}
var rng := RandomNumberGenerator.new()
var rooms := []
var near
var interior
var pan := AudioEffectPanner.new()
var hum: AudioStreamPlayer
var blackout := false
var pulse_left := 0.
var pulse_center := Vector2.ZERO
var pulse_radius := 0.
var director
var actor

func setup(d):
	director = d
	actor = d._player()
	rng.seed = d.rng.seed ^ 0x532C4
	add_to_group("secret_controller")
	if DisplayServer.get_name()=="headless":
		return
	var sound := AudioStreamWAV.new()
	sound.mix_rate = 22050
	sound.format = AudioStreamWAV.FORMAT_16_BITS
	sound.loop_mode = AudioStreamWAV.LOOP_FORWARD
	sound.loop_end = sound.mix_rate
	var samples := PackedByteArray()
	samples.resize(sound.mix_rate*2)
	for i in sound.mix_rate:
		var t := TAU*i/sound.mix_rate
		samples.encode_s16(2*i,int(8500*(sin(t*110)+.4*sin(t*220)+.28*sin(t*333))*(.65+.35*cos(t*2))))
	sound.data = samples
	hum = AudioStreamPlayer.new()
	hum.stream = sound
	AudioServer.add_bus()
	var bus := AudioServer.bus_count-1
	AudioServer.set_bus_name(bus,"Secret"+str(get_instance_id()))
	AudioServer.add_bus_effect(bus,pan)
	hum.bus = AudioServer.get_bus_name(bus)
	add_child(hum)


func _exit_tree():
	if is_instance_valid(hum):
		var bus := AudioServer.get_bus_index(hum.bus)
		if bus>0: AudioServer.remove_bus(bus)


func start_piece(piece: Node2D, dark: bool):
	blackout = dark
	if piece.has_meta("secret_checked"):
		return
	piece.set_meta("secret_checked",true)
	if rng.randf()*100.<director.secret_chance:
		place(piece)


func place(piece: Node2D, requested := "") -> Dictionary:
	var lamps := []
	var high := []
	var base: float = piece.get_meta("piece").get("base_level",0)*CB.Elevation.STEP
	for lamp in get_tree().get_nodes_in_group("light_fixture"):
		if piece.is_ancestor_of(lamp) and lamp.has_method("set_grid"):
			lamps.append(lamp)
	for deck in get_tree().get_nodes_in_group("elevation"):
		if not piece.is_ancestor_of(deck) or deck.district or deck.flat_outline.size()<3:
			continue
		if deck.height>base and not deck.route_to_ground().is_empty() and deck.height_at(deck.global_position)>=deck.height-1:
			high.append([deck.global_position,deck.height])
	var spots := _spots(piece,base)
	if spots.is_empty() and high.is_empty():
		return {}
	var pool := ROOMS.keys()
	if high.is_empty() and base==0:
		pool.erase("roof")
	if lamps.is_empty():
		pool.erase("server")
	if spots.size()<4:
		pool.erase("cache")
	if spots.size()<2:
		pool.erase("armory")
	if spots.is_empty():
		pool = ["roof"]
	var id: String = requested if requested!="" else pool[rng.randi_range(0,pool.size()-1)]
	if id not in pool:
		return {}
	var room := {"id":id,"data":ROOMS[id],"piece":piece,"lamps":lamps,"markers":[],"keys":0,"open":id in ["clinic","roof"],"spent":false,"bonus":id!="cache" and rng.randf()<.05,"stock":[],"hits":0,"attempts":0}
	var door = high[rng.randi_range(0,high.size()-1)] if id=="roof" and not high.is_empty() else spots.pop_front()
	_add(room,door,"door")
	for i in (3 if id=="cache" else (1 if id=="armory" else 0)):
		_add(room,spots.pop_front(),"code" if id=="cache" else "key")
	rooms.append(room)
	return room


func _spots(piece: Node2D, base: float) -> Array:
	var result := []
	var nav: RID = actor.get_world_2d().navigation_map
	var cells := []
	for x in 7:
		for y in 7:
			cells.append(Vector2(x,y))
	for i in range(cells.size()-1,0,-1):
		var j := rng.randi_range(0,i)
		var a = cells[i]
		cells[i] = cells[j]
		cells[j] = a
	for cell in cells:
		var want: Vector2 = piece.global_position+CB.tile_pos(cell.x,cell.y)
		var spot := NavigationServer2D.map_get_closest_point(nav,want)
		if spot.distance_to(want)>36 or result.any(func(other): return ((other[0]-spot)*Vector2(1,2)).length()<330):
			continue
		if director.stations.machines.any(func(m): return is_instance_valid(m) and ((m.global_position-spot)*Vector2(1,2)).length()<260):
			continue
		var floor_at := CB.WalkableScript.level_height(get_tree(),spot)
		if absf(floor_at[0]-base)>8:
			continue
		if base==0 and not director._reachable(nav,actor,spot):
			continue
		result.append([spot,base])
		if result.size()==4:
			break
	return result


func _add(room: Dictionary, spot: Array, role: String):
	var marker := Marker.new()
	marker.room = room
	marker.role = role
	marker.lift = spot[1]
	marker.position = room.piece.to_local(spot[0])
	room.piece.add_child(marker)
	room.markers.append(marker)


func blackout_pulse(at: Vector2, radius: float, duration: float):
	pulse_center = at
	pulse_radius = radius
	pulse_left = duration


func _process(delta):
	pulse_left = maxf(0.,pulse_left-delta)
	near = null
	var distance := 162.
	if director.events.active!="blood":
		for gate in director.districts.gates:
			if gate.id=="meat" and not gate.open: gate.spent = true
	var closest := 800.
	if not director.arena and director.stations._available() and director.stations.encounter=="":
		for room in rooms:
			if room.spent:
				continue
			if room.id=="server" and not room.open:
				room.open = room.lamps.all(func(l): return not is_instance_valid(l) or l.is_broken())
			if room.id=="market":
				room.open = (blackout and director.phase==director.Phase.FIGHT) or (pulse_left>0 and pulse_center.distance_to(room.markers[0].global_position)<pulse_radius)
			for clue in room.markers:
				if clue.taken:
					continue
				var d: float = ((actor.global_position-clue.global_position)*Vector2(1,2)).length()
				if d<closest:
					closest = d
					pan.pan = clampf((clue.global_position.x-actor.global_position.x)/500.,-.85,.85)
				if absf(actor.height-clue.lift)>28 or d>=distance:
					continue
				near = clue
				distance = d
	if near and not near.seen:
		near.seen = true
		MenuAudio.play("reveal")
	if hum:
		var gain := (1.-closest/800.)*Settings.city_volume*.0025
		if gain>.001:
			hum.volume_db = linear_to_db(gain)
			if not hum.playing:
				hum.play()
		elif hum.playing:
			hum.stop()


func hint() -> String:
	var room: Dictionary = near.room
	if room.has("district"):
		return director.districts.hint(near)
	if near.role!="door":
		return "Take access code" if near.role=="code" else "Take security keycard"
	if room.open:
		return "Enter "+room.data[0]
	if room.id=="cache":
		return "Access codes   %d / 3   /   Search this block" % room.keys
	if room.id=="server":
		return "Lights still online   %d   /   Disable them all" % room.lamps.filter(func(l): return is_instance_valid(l) and not l.is_broken()).size()
	return room.data[6]


func interact():
	if not near or interior or near.taken or near.room.spent:
		return
	var room: Dictionary = near.room
	if room.has("district"):
		director.districts.interact(near)
		return
	if near.role!="door":
		near.taken = true
		near.hide()
		near = null
		room.keys += 1
		room.open = room.keys>=(3 if room.id=="cache" else 1)
		MenuAudio.play("upgrade")
		director.stations.notice("Security keycard acquired" if room.id=="armory" else "Access codes   %d / 3" % room.keys)
		return
	if not room.open:
		if room.id=="den":
			near.crack()
			return
		if room.id!="arcade":
			MenuAudio.play("denied")
			director.stations.notice(hint())
			return
		room.open = true
	Run.discover_room(room.id)
	interior = Interior.new()
	interior.room = room
	interior.actor = actor
	interior.closed.connect(func(message):
		interior = null
		near = null
		if message!="":
			director.stations.notice(message))
	add_child(interior)
