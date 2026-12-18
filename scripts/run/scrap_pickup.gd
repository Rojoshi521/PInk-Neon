extends Node2D
## Use floor distances for both attraction and merging in the 2:1 projection.
const ISO := Vector2(1,2)
const STACK_RADIUS := 185.
const PULL_RADIUS := 260.
const COLLECT_RADIUS := 110.
const INK := Color("251328")
const GOLD := Color("ffba36")
var _last_check := Vector2.INF
var player: Node2D
var value := 5
var lift := 0.0
var phase := 0.0


static func drop_for(npc: Node2D, actor: Node2D, economy: bool, extra := 0) -> void:
	var bonus := 15 if Run.has("wanted") and npc.get("is_elite") == true else 0
	if Run.chip_set(36,2) and npc.get("is_elite")==true: bonus += 10
	if npc.get("bonus_scrap") != null:
		bonus += int(npc.bonus_scrap)
	if not economy and bonus == 0:
		return
	var pickup := new()
	pickup.player = actor
	pickup.value = (pickup.value if economy else 0) + bonus + extra
	pickup.value *= npc.get_meta("mutation_scrap",1)
	pickup.value += npc.get_meta("mutant_bonus",0)
	pickup.position = npc.position
	pickup.lift = npc.height if npc.get("height") != null else 0.0
	npc.get_parent().add_child(pickup)


## Bank only this rider's unclaimed stacks. A kill, a pull and a clear
## can all happen in the same frame, before queued nodes leave the tree.
static func bank(actor: Node2D) -> int:
	if not is_instance_valid(actor) or actor.dead:
		return 0
	var total := 0
	for stack in actor.get_tree().get_nodes_in_group("scrap_stack"):
		if stack.player==actor and not stack.is_queued_for_deletion():
			total += stack.value
			stack.queue_free()
	if total>0:
		_credit(actor,total)
	return total


static func _credit(actor: Node2D, amount: int):
	Run.scrap += amount
	if Run.scrap_collected.has_connections():
		Run.scrap_collected.emit(amount)
	else:
		# The standalone alley has no station HUD.
		preload("res://scripts/effects/float_text.gd").show_at(actor.get_parent(),
			actor.global_position-Vector2(0,actor.height+145),"+%d SCRAP" % amount,GOLD,17)


func _ready() -> void:
	add_to_group("loose_pickup")
	add_to_group("scrap_stack")
	# Raised walkways draw at z=0. Keep street loot below actors and
	# raised loot in the same Y-sorted layer as its occupants.
	z_index = 1 if lift>0. else -1
	phase = fmod(position.x * .05, TAU)
	var mat := CanvasItemMaterial.new()
	mat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	material = mat


# Recheck moving loot on belts
# and in floods without rescanning the whole group for stationary piles.
func _merge() -> bool:
	_last_check = global_position
	var nearest = null
	var best := STACK_RADIUS
	for other in get_tree().get_nodes_in_group("scrap_stack"):
		if other==self or other.is_in_group("train_cargo") or other.is_queued_for_deletion() or other.player!=player or other.get_parent()!=get_parent():
			continue
		if absf(other.lift-lift)>12.:
			continue
		var distance: float = ((other.global_position-global_position)*ISO).length()
		if distance<best:
			nearest = other
			best = distance
	if not nearest:
		return false
	# Anchor at the more accessible drop, so a merge never pulls it
	# out of reach just as the player runs over it.
	if is_instance_valid(player) and ((global_position-player.global_position)*ISO).length_squared() < ((nearest.global_position-player.global_position)*ISO).length_squared():
		nearest.global_position = global_position
		nearest.lift = lift
	nearest.value += value
	nearest.queue_redraw()
	queue_free()
	return true


func _process(delta: float) -> void:
	if is_queued_for_deletion():
		return
	phase += delta*3.5
	queue_redraw()
	if global_position.distance_squared_to(_last_check)>16.*16. and _merge():
		return
	if not is_instance_valid(player) or player.dead or absf(player.height-lift)>=40.:
		return
	var offset := player.global_position-global_position
	var distance := (offset*ISO).length()
	if distance<=COLLECT_RADIUS:
		queue_free()
		_credit(player,value)
	elif distance<=PULL_RADIUS*(1.75 if "gravity" in Run.mutation_perks else 1.)*(1.4 if Run.chip_set(23,2) else 1.):
		global_position += offset*minf(1.,1250.*delta/distance)


func _covers(actor: Node2D) -> bool:
	var delta := global_position-actor.global_position
	delta.y += actor.height-lift
	return absf(delta.x)<58. and delta.y>=-165. and delta.y<50.


func _draw() -> void:
	# A bridge can project right over a character walking underneath.
	if lift>0.:
		if is_instance_valid(player) and _covers(player):
			return
		for actor in get_tree().get_nodes_in_group("npc"):
			if not actor.dead and actor.is_visible_in_tree() and _covers(actor):
				return
	var center := Vector2.UP*lift
	var pulse := .5+.5*sin(phase)
	var layers := clampi(1+value/10,1,3)
	draw_set_transform(center,0,Vector2(1,.5))
	draw_circle(Vector2.ZERO,31.+pulse*3.,Color(1,.55,.07,.16))
	draw_circle(Vector2.ZERO,24.,Color(INK,.86))
	draw_arc(Vector2.ZERO,25.,0,TAU,32,Color(GOLD,.8),2.,true)
	draw_set_transform(center,0,Vector2.ONE)
	# Inset gold plates follow the cell edges. Only larger drops need a number.
	for i in layers:
		var o := Vector2(0,-6-i*6-pulse*2)
		var face := PackedVector2Array([o+Vector2(-19,0),o+Vector2(4,-11),o+Vector2(19,-4),o+Vector2(-4,7)])
		draw_colored_polygon(face,Color("ffe888") if i==layers-1 else GOLD)
		draw_polyline([face[0],face[1],face[2],face[3],face[0]],INK,3,true)
		draw_line(face[0]+Vector2(2,0),face[1],Color.WHITE,1.5,true)
	if value>5:
		var text := str(value)
		var font := ThemeDB.fallback_font
		var at := Vector2(-36,-18-layers*6)
		draw_string_outline(font,at,text,HORIZONTAL_ALIGNMENT_CENTER,72,17,5,INK)
		draw_string(font,at,text,HORIZONTAL_ALIGNMENT_CENTER,72,17,Color("ffea91"))
