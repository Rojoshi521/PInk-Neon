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

var _last := {}     # "character id:light id" -> {time, colour}
var _clock := 0.0   # game seconds (not real time: pauses and fast-forwarded tests stay right)


func _physics_process(delta: float) -> void:
	_clock += delta
	if not enabled:
		return
	var now := _clock
	var people: Array = []
	var p := get_tree().get_first_node_in_group("player")
	if p and p.get("dead") != true:
		people.append(p)
	for h in get_tree().get_nodes_in_group("npc"):
		if h.get("dead") != true:
			people.append(h)
	for light in get_tree().get_nodes_in_group("light_fixture"):
		if not light.is_lit():
			continue
		for who in people:
			if not who.has_method("light_hit") or not light.covers(who.global_position, who.height):
				continue
			var key := "%d:%d" % [who.get_instance_id(), light.get_instance_id()]
			var rec = _last.get(key)
			if rec != null and rec.colour == light.colour and now - rec.time < repeat_time:
				continue
			_last[key] = {"time": now, "colour": light.colour}
			var landed = who.light_hit(light.colour, light)
			# teleported into another light: don't let that one hit straight away
			if landed is Node and landed.is_in_group("light_fixture"):
				_last["%d:%d" % [who.get_instance_id(), landed.get_instance_id()]] = {"time": now, "colour": landed.colour}
