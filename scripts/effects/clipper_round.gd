extends "res://scripts/effects/mirror_shard.gd"

const Burst = preload("res://scripts/effects/explosion.gd")
var explosive := false


func _impact(target: Object, at: Vector2, lift: float) -> void:
	super._impact(target,at,lift)
	if explosive:
		var floor_at := at+Vector2.DOWN*lift
		var hero = get_tree().get_first_node_in_group("player")
		var close_height: bool = hero != null and absf(hero.height+85.-lift) < 55.
		Burst.blast(get_parent(),floor_at,108.,damage*2.,color,{"source_name":info.get("source_name","Clipper")},close_height)


func _draw():
	draw_line(Vector2(-minf(_tail,43.),0),Vector2.ZERO,Color(color,.5),7.,true)
	draw_circle(Vector2.ZERO,7. if info.has("spectrum") else 4.,color)
	draw_circle(Vector2.ZERO,2.5,Color.WHITE)
