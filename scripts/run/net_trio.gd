extends "res://scripts/trio.gd"
## Share the player's skill triggers, but aim their effects at the echo's opponent.
func nearest(from: Vector2, _dir: Vector2, reach: float) -> Node:
	if is_instance_valid(p.player) and from.distance_to(p.player.global_position)<reach and p._can_see_player(true):
		return p.player
	return null

func _sting(i: int, target: Node) -> void:
	var damage: float = (13. if build.skill("venom_sac") else 8.)*build.mult("dmg")
	var shot = p.launch_shot(target.global_position,damage,{"kind":"companion","stinger":true},_orbit(i),true)
	shot.pierce = int(build.skill("twin_sting"))

func _discharge(damage: float) -> void:
	if not p.dead:
		if build.skill("feedback"): p.restore_shield(5)
		p.cue("short_circuit")
		_burst(global_position,459 if build.skill("wide_arc") else 340,damage,RED,"short_circuit")

func _burst(at: Vector2, radius: float, damage: float, tint: Color, _kind: String):
	p.kit.pulse(at,radius,damage,tint)

func _pollination_targets(foe: Node) -> Array:
	return [p.rider] if foe!=p.rider and not p.rider.dead else []
