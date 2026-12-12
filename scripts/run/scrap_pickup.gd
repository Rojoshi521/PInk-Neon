extends Node2D
## A small pickup on the floor. The combat world owns its lifetime.
var player: Node2D
var value := 5


func _process(_delta: float) -> void:
	if is_instance_valid(player) and not player.dead:
		var d := (player.global_position - global_position) * Vector2(1, 2)
		if d.length() < 110.0 and player.height < 50:
			Run.scrap += value
			preload("res://scripts/effects/float_text.gd").show_at(get_parent(), global_position - Vector2(0,60),
				"+%d SCRAP" % value, Color("ffd175"), 17)
			queue_free()


func _draw() -> void:
	draw_circle(Vector2.ZERO, 24, Color(1,.6,.06,.13))
	for offset in [Vector2(-5,2), Vector2(5,-5)]:
		draw_rect(Rect2(offset - Vector2(10,8),Vector2(20,16)), Color("301434"))
		draw_rect(Rect2(offset - Vector2(8,6),Vector2(16,12)), Color("ffba43"), false, 3)
		draw_line(offset - Vector2(4,0),offset + Vector2(4,0),Color.WHITE,2)
