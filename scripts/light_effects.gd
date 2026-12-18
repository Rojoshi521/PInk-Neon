extends Node
## Goes in the level. Watches every coloured light (street lamps, wall lights, bettys, floor
## lights, half walls) and everyone standing in them. Stepping into a light gives its colour's
## effect - henchmen get buffed, the player gets debuffed - and staying in it gives it again
## every few seconds. If the light changes colour while you're in it, the new colour hits at once.
##
## What each colour does is set on the characters: the Player's "Light Debuffs" settings and
## each henchman's "Light Buffs" settings.

## Seconds between hits while you stay in the same light.
@export var repeat_time := 3.0
## Set false to switch the whole thing off (lights become just lights).
@export var enabled := true

const Lamp = preload("res://scripts/lamp_colors.gd")
var _last := {}     # character id -> light id -> {time, colour}
var _prune_at := 0.
var _clock := 0.0   # game seconds (not real time: pauses and fast-forwarded tests stay right)


func _physics_process(delta: float) -> void:
	_clock += delta
	if not enabled:
		return
	if _clock>=_prune_at:
		_prune_at = _clock+5.
		for id in _last.keys():
			if not is_instance_id_valid(id):
				_last.erase(id)
			else:
				for key in _last[id].keys():
					if _clock-_last[id][key].time>=repeat_time: _last[id].erase(key)
	var people := get_tree().get_nodes_in_group("npc")
	var player := get_tree().get_first_node_in_group("player")
	# Never consume a light's repeat timer during travel.
	if player and not (player.has_method("light_immune") and player.light_immune()):
		people.push_front(player)
	for i in range(people.size()-1,-1,-1):
		if people[i].get("dead")==true or not people[i].has_method("light_hit"):
			people.remove_at(i)
	if people.is_empty():
		return
	# Index actors once, including distant enemies. Recompute current bounds
	# for moving or pulsing lamps. Keep fixture order for simultaneous hits.
	var xs := PackedFloat64Array()
	var actors := []
	var positions := PackedVector2Array()
	for actor in people:
		var p: Vector2 = actor.global_position
		var index := xs.bsearch(p.x,false)
		xs.insert(index,p.x)
		actors.insert(index,actor)
		positions.insert(index,p)
	for light in get_tree().get_nodes_in_group("light_fixture"):
		var start := 0
		var end := actors.size()
		var bounds := Rect2()
		var fixture := light is Lamp
		if fixture:
			bounds = light.contact_bounds()
			start = xs.bsearch(bounds.position.x)
			end = xs.bsearch(bounds.end.x)
			if start == end: continue
		if not light.is_lit(): continue
		var key := light.get_instance_id()
		for i in range(start,end):
			var pos := positions[i]
			if fixture and not bounds.has_point(pos): continue
			var who: Node = actors[i]
			if not light.covers(pos,who.height): continue
			var contacts: Dictionary = _last.get_or_add(who.get_instance_id(),{})
			var rec = contacts.get(key)
			if rec != null and rec.colour == light.colour and _clock-rec.time<repeat_time:
				continue
			contacts[key] = {"time": _clock, "colour": light.colour}
			who.light_hit(light.colour,light)
