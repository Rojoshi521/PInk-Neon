extends "res://scripts/run/scrap_pickup.gd"
## A manifested case remains separate from ordinary stacks until collected
## or auto-banked at round end.
var age := 0.

func _ready():
	super._ready()
	add_to_group("train_cargo")
	z_index = 2
	value = 15


func _process(delta: float):
	if is_queued_for_deletion(): return
	age += delta
	queue_redraw()
	if age < .8 or not is_instance_valid(player) or player.dead: return
	if absf(player.height-lift) >= 48. or ((player.global_position-global_position)*ISO).length() > 150.: return
	queue_free()
	_credit(player,value)
	MenuAudio.play("reward")
	var d := get_tree().get_first_node_in_group("run_director")
	if d and d.get("stations"): d.stations.notice("Train cargo   /   +15 Scrap")


func _draw():
	var origin := Vector2.UP*lift
	draw_set_transform(origin,0.,Vector2(1,.5))
	draw_circle(Vector2.ZERO,94.,Color(GOLD,.2))
	draw_arc(Vector2.ZERO,88.+sin(age*6.)*7.,0.,TAU,48,GOLD,4.,true)
	draw_set_transform(origin,0.,Vector2.ONE)
	var bottom := Vector2(0,29.-pow(1.-minf(age/.48,1.),2)*180.)
	var h := Vector2.UP*64.
	for i in 4:
		draw_line(bottom,bottom+Vector2.UP*300,Color(GOLD,.08),90.-i*22.)
	for side in [-1,1]:
		var corner := bottom+Vector2(66*side,-33)
		var face := PackedVector2Array([bottom,corner,corner+h,bottom+h,bottom])
		draw_colored_polygon(face,Color("381e40" if side<0 else "1d1732"))
		draw_polyline(face,GOLD,5,true)
		for k in [.19,.81]:
			var p := bottom.lerp(corner,k)
			draw_line(p,p+h,GOLD,8)
		var m := bottom.lerp(corner,.5)+h*.5
		draw_polyline([m+Vector2(0,-14),m+Vector2(11,-5*side),m+Vector2(0,14),m-Vector2(11,-5*side),m+Vector2(0,-14)],Color.WHITE,4.)
	draw_colored_polygon([bottom+h,bottom+h+Vector2(66,-33),bottom+h+Vector2(0,-66),bottom+h+Vector2(-66,-33)],Color("ffce55"))
	draw_line(bottom+h+Vector2(-36,-18),bottom+h+Vector2(30,-51),INK,10)
