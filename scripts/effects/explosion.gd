extends "res://scripts/effects/effect_pool.gd"
## A burst of energy on the floor that hurts everyone of one side inside it (enemies for the
## player's blasts, the player for enemy ones). Used by Chain Reaction, Spectral Pulse and the Arc Mine.
##
## Make one with Explosion.blast(parent, where, radius, damage, colour, info) - info is passed to
## each hit() (e.g. {"player": true, "ability": true}). damage 0 = just a stagger/knockback.

const Sparks = preload("res://scripts/effects/sparks.gd")

var radius := 140.0
var damage := 30.0
var color := Color(1.0, 0.4, 0.8)
var info := {}
var hurts_player := false
var stagger := 0.0            ## seconds enemies are knocked off balance
var knockback := 0.0          ## how hard they're pushed away (pixels/second)
var exclude: Node = null      ## the enemy that set it off (Chain Reaction) - not hurt again
var _t := 0.0


static func blast(parent: Node, where: Vector2, r: float, dmg: float, col: Color, hit_info := {}, against_player := false) -> Node2D:
	var e = take(load("res://scripts/effects/explosion.gd"))
	if hit_info.get("player",false) and parent.is_inside_tree():
		var rider = parent.get_tree().get_first_node_in_group("player")
		if rider and rider.get("sets") and rider.sets.pair(10):
			r *= 1.15
			if hit_info.get("kind","")=="chain_reaction" and rider.sets.full(10):
				dmg *= rider.sets.reaction_mult()
				hit_info["ignite"] = true
	e.radius = r
	e.damage = dmg
	e.color = col
	e.info = hit_info
	e.hurts_player = against_player
	e.stagger = hit_info.get("stagger", 0.0)
	e.knockback = hit_info.get("knockback", 0.0)
	e.exclude = hit_info.get("exclude", null)
	# _ready creates the sparks immediately, so place the blast before it runs.
	e.position = parent.to_local(where) if parent is Node2D else where
	parent.add_child(e)
	return e


func _reset_effect():
	_t = 0.
	info = {}
	exclude = null


func _ready() -> void:
	reset_physics_interpolation()
	z_index = 24
	z_as_relative = false
	material = shared_material()
	call_deferred("_hurt")
	for i in 4:
		var s := Sparks.take(Sparks) as Sparks
		s.position = position - Vector2(0, 20)
		s.direction = Vector2.UP.rotated(i * PI / 2.0 + 0.4)
		s.color = color
		s.count = 8
		s.life = 0.35
		get_parent().add_child(s)


func _hurt() -> void:
	if damage>0:
		var lift: float = preload("res://scripts/walkable.gd").level_height(get_tree(),global_position)[0]
		var street := get_tree().get_first_node_in_group("street_terrain")
		var chain := {}
		if street and street.get_world_2d()==get_world_2d() and street.reactions.combat():
			chain = street.reactions.begin(street.world_key(global_position),info.get("player",false))
			var element := "electric" if info.get("electric",false) else "blast"
			street.reactions.area(global_position,lift,radius+80.,element,chain)
			if info.get("ignite",false):
				street.reactions.area(global_position,lift,radius+80.,"electric",chain)
				preload("res://scripts/effects/barrel_burst.gd").damage_barrels(self,global_position,radius,lift,9999.,true,chain)
			if info.get("player",false):
				get_tree().call_group("mutation_city","area_damage",global_position,lift,radius,damage)
		if get_tree().has_group("breakable_barrel"):
			preload("res://scripts/effects/barrel_burst.gd").damage_barrels(self,global_position,radius,lift,damage,info.get("player",false),chain)
		var city = get_tree().get_first_node_in_group("city_life")
		if city:
			city.blast(global_position,radius)
	var clean := info.duplicate()
	clean.blast_fx = true
	if not clean.get("electric",false): clean.incendiary = true
	clean.erase("exclude")
	if hurts_player:
		var p := get_tree().get_first_node_in_group("player")
		if p and p.get("dead") != true and _inside(p.global_position):
			if damage > 0.0:
				var pi := {"kind": "explosive", "knockback": knockback, "source_name":info.get("source_name","Unknown")}
				p.hit(damage, p.global_position - Vector2(0, 100), (p.global_position - global_position).normalized(), pi)
		return
	for n in get_tree().get_nodes_in_group("npc"):
		if n == exclude or n.get("dead") == true or not _inside(n.global_position):
			continue
		var dir: Vector2 = (n.global_position - global_position).normalized()
		if damage > 0.0:
			var lift: float = n.height if "height" in n else 0.
			n.hit(damage,n.global_position-Vector2(0,100.+lift),dir,clean)
		if n.has_method("stagger") and (stagger > 0.0 or knockback > 0.0):
			n.stagger(stagger, dir * knockback)
	# blasts break lights too
	for l in get_tree().get_nodes_in_group("light_fixture")+get_tree().get_nodes_in_group("decorative_light"):
		var foot: Vector2 = l.global_position + Vector2.DOWN*float(l.get("mount_lift") if "mount_lift" in l else 0.)
		if l.has_method("hit") and _inside(foot) and damage > 0.0:
			l.hit(damage, l.global_position - Vector2(0, 40), Vector2.UP, clean)


func _inside(p: Vector2) -> bool:
	var d := p - global_position
	return Vector2(d.x, d.y * 2.0).length() <= radius     # an ellipse on the floor


func _process(delta: float) -> void:
	_t += delta
	if _t >= 0.45:
		_retire()
		return
	queue_redraw()


func _draw() -> void:
	var k := _t / 0.45
	var r := radius * (0.35 + 0.75 * k)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.5))
	draw_circle(Vector2.ZERO, r, Color(color, 0.35 * (1.0 - k)))
	draw_arc(Vector2.ZERO, r, 0.0, TAU, 16*(1+Graphics.effects), Color(color.lightened(0.4), 0.9 * (1.0 - k)), 6.0 * (1.0 - k) + 1.0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if Graphics.effects==0: return
	draw_circle(Vector2(0, -30.0 * k), 40.0 * (1.0 - k) + 6.0, Color(color.lightened(0.6), 0.6 * (1.0 - k)))
