extends Node2D
## A small pickup on the floor. The combat world owns its lifetime.
var player: Node2D
var value := 5
var lift := 0.0
var phase := 0.0


static func drop_for(npc: Node2D, actor: Node2D, economy: bool, extra := 0) -> void:
	var bonus := 15 if Run.has("wanted") and npc.get("is_elite") == true else 0
	if npc.get("bonus_scrap") != null:
		bonus += int(npc.bonus_scrap)
	if not economy and bonus == 0:
		return
	var pickup := new()
	pickup.player = actor
	pickup.value = (pickup.value if economy else 0) + bonus + extra
	pickup.position = npc.position
	pickup.lift = npc.height if npc.get("height") != null else 0.0
	npc.get_parent().add_child(pickup)


func _ready() -> void:
	add_to_group("loose_pickup")
	z_index = 4
	phase = fmod(position.x * .05, TAU)
	var mat := CanvasItemMaterial.new()
	mat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	material = mat


func _process(delta: float) -> void:
	phase += delta * 3.5
	queue_redraw()
	if is_instance_valid(player) and not player.dead:
		var d := (player.global_position - global_position) * Vector2(1, 2)
		if d.length() < 110.0 and absf(player.height - lift) < 40:
			Run.scrap += value
			preload("res://scripts/effects/float_text.gd").show_at(get_parent(), global_position - Vector2(0,60 + lift),
				"+%d SCRAP" % value, Color("ffd175"), 17)
			queue_free()


func _draw() -> void:
	var pulse := .5 + .5 * sin(phase)
	var gold := Color("ffbe36")
	var ink := Color("211229")
	var center := Vector2.UP * lift
	draw_set_transform(center, 0, Vector2(1,.5))
	draw_circle(Vector2.ZERO, 52 + pulse*6, Color(1,.55,.07,.16))
	draw_circle(Vector2.ZERO, 37, Color(.12,.05,.09,.78))
	draw_arc(Vector2.ZERO, 37, 0, TAU, 36, gold, 4,true)
	draw_arc(Vector2.ZERO, 43 + pulse*12, 0, TAU, 36, Color(gold,1-pulse), 2,true)
	draw_set_transform(center, 0, Vector2.ONE)
	draw_colored_polygon([Vector2(-20,-8),Vector2(-5,-108),Vector2(5,-108),Vector2(20,-8)],
		Color(1,.64,.09,.18))
	var tip := Vector2.UP * (79 + pulse * 8)
	draw_polyline([tip+Vector2(-12,-8), tip, tip+Vector2(12,-8)],ink,9,true)
	draw_polyline([tip+Vector2(-12,-8), tip, tip+Vector2(12,-8)],Color("fff4af"),5,true)
	# Stacked gold salvage plates with a dark rim and bright cut edges.
	for i in 3:
		var o := Vector2(0,-10 - i*10 - pulse*5)
		var face := PackedVector2Array([o+Vector2(-25,0),o+Vector2(6,-14),o+Vector2(25,-4),o+Vector2(-6,10)])
		draw_colored_polygon(face,Color("ffe888") if i == 2 else gold)
		draw_polyline([face[0],face[1],face[2],face[3],face[0]],ink,4,true)
		draw_line(face[0]+Vector2(2,0),face[1],Color.WHITE,2,true)
	var font := ThemeDB.fallback_font
	var label := "%d SCRAP" % value
	draw_string_outline(font,Vector2(-70,-51),label,HORIZONTAL_ALIGNMENT_CENTER,140,18,6,ink)
	draw_string(font,Vector2(-70,-51),label,HORIZONTAL_ALIGNMENT_CENTER,140,18,Color("ffe693"))
