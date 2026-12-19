extends "res://scripts/effects/effect_pool.gd"
## A fast bullet drawn as a glowing tracer streak, flying at chest height.
##
## What it can hit is worked out ON THE FLOOR, the same way line of sight works: the bullet's
## path is followed along the ground (its drawn position moved down by its height), and it
## stops on the bases of things - walls, a lamp's foot, a crate - and on characters' feet
## (physics layers 1 and 4). So the top of a tall lamp drawn across the screen doesn't block a
## shot that passes behind it. On a hit it makes sparks and calls the thing's hit() function,
## if it has one.

const Sparks = preload("res://scripts/effects/sparks.gd")

var direction := Vector2.RIGHT
static var sequence := 0
var shot_id := 0
var speed := 2600.0
var max_distance := 1800.0
var damage := 10.0
var color := Color(1.0, 0.5, 0.85)
var exclude: Array[RID] = []          ## Physics bodies to ignore (the shooter).
var height := 0.0                     ## How far above the floor it flies (screen pixels).
var height_rate := 0.0                ## How much it climbs (+) or drops (-) per pixel it travels (shooting up/down between levels).
var light_target: Area2D
var hit_layers := 1 | 8               ## Bases of things (layer 1) + characters' feet (layer 4).
var info := {}                        ## Passed to what it hits: who fired it, crit, bleed... (see hit())
var pierce := 0                       ## Enemies it goes through before stopping.
var ricochet := 0.0                   ## Chance to bounce off to another enemy when it hits one (Ricochet chip).
var width := 1.0                      ## how thick the streak is drawn (Rupture: 3)

var storm := false
var seeking: Node
var _traveled := 0.0
var _tail := 0.0                      ## Tracer length grows from 0 so it starts at the muzzle.


var _ray := PhysicsRayQueryParameters2D.new()


func _reset_effect():
	direction = Vector2.RIGHT
	speed = 2600.
	max_distance = 1800.
	damage = 10.
	color = Color(1.,.5,.85)
	exclude = []
	height = 0.
	height_rate = 0.
	light_target = null
	hit_layers = 1 | 8
	info = {}
	pierce = 0
	ricochet = 0.
	width = 1.
	storm = false
	seeking = null
	_traveled = 0.
	_tail = 0.
	_ray.exclude = []


func _ready() -> void:
	sequence += 1
	shot_id = sequence
	reset_physics_interpolation()
	var source = info.get("attacker")
	if is_instance_valid(source) and source.has_method("terrain_attack"):
		source.terrain_attack()
	material = shared_material(info.has("weapon"))
	rotation = (direction - Vector2(0.0, height_rate)).angle()   # as drawn: climbing/dropping tilts it
	if not info.get("player", false):
		add_to_group("enemy_bullet")
		var shooter = info.get("attacker")
		if is_instance_valid(shooter) and shooter.get("display_name"):
			info["source_name"] = str(shooter.display_name)
	else:
		hit_layers |= 1 << 10  # Destructible enemy drones
		if get_tree().has_group("digital_echo"): add_to_group("net_player_shot")


func _physics_process(delta: float) -> void:
	# Keep speed in base units when a ricochet copies it to a new shot.
	delta *= Run.Pace.PROJECTILE
	if is_instance_valid(seeking) and not seeking.dead and seeking.get("steam_hidden")!=true:
		var offset: Vector2 = seeking.global_position - global_position - Vector2(0,height)
		if offset.length() > 1:
			direction = offset.normalized()
			height_rate = (100 + seeking.height - height) / maxf(offset.length(), speed * delta)
			rotation = direction.angle()
	var enemy: bool = not info.get("player", false)
	if enemy and "time" in Run.mutation_perks: delta *= .9
	if not enemy and "gravity" in Run.mutation_perks: delta *= 1.1
	var terrain = get_tree().get_first_node_in_group("street_terrain")
	if terrain and terrain.director and terrain.director.mutations.live:
		delta *= terrain.director.mutations.projectile(self,global_position+Vector2.DOWN*height,delta,enemy)
	if enemy:
		delta *= Run.enemy_time            # Time Fracture slows enemy shots
		for f in get_tree().get_nodes_in_group("stasis_field"):
			if f.contains(global_position + Vector2(0.0, height)):
				delta *= 0.25          # Stasis Projector
				break
	elif is_in_group("net_player_shot"):
		var scale_factor := 1.
		for echo in get_tree().get_nodes_in_group("digital_echo"):
			if not echo.dead:
				scale_factor = minf(scale_factor,echo.kit.bullet_speed_at(global_position+Vector2.DOWN*height))
		delta *= scale_factor
	# Keep both teams' range independent of the length of the final tick.
	if enemy and (Run.chip_set(19) or Run.chip_set(21) or Run.chip_set(26)):
		var rider = get_tree().get_first_node_in_group("player")
		if rider and rider.get("sets"):
			var start := global_position+Vector2.DOWN*height
			var factor: float = rider.sets.projectile(self,start,start+direction*speed*delta)
			if factor<=0.:
				_retire()
				return
			delta *= factor
	elif not enemy and Run.chip_set(4,2): delta *= 1.1
	var distance := minf(speed * delta, max_distance - _traveled)
	if distance<=0.:
		if _traveled>=max_distance: _retire()
		return
	var ground := global_position + Vector2(0.0, height)
	if terrain:
		terrain.steer(self,ground,delta)
	var step := direction * distance
	# a Hardlight Dome stops enemy shots coming in from outside
	if enemy:
		for dome in get_tree().get_nodes_in_group("hardlight_dome"):
			if dome.contains(ground + step) and not dome.contains(ground):
				var sp := Sparks.take(Sparks) as Sparks
				sp.global_position = global_position
				sp.direction = -direction
				sp.color = Color(0.4, 0.8, 1.0)
				get_parent().add_child(sp)
				_retire()
				return
	var query := _ray
	query.from = ground
	query.to = ground + step
	query.collision_mask = hit_layers
	query.exclude = exclude
	query.collide_with_areas = true
	# A point-blank player shot can start inside an enlarged target.
	query.hit_from_inside = not enemy
	var hit := get_world_2d().direct_space_state.intersect_ray(query)
	if not enemy and is_instance_valid(light_target) and light_target.collision_layer:
		# Test the actual visible shot segment, clipped by the first solid.
		var limit := ground.distance_to(hit.position) if hit else distance
		var visible_step := (direction - Vector2.DOWN*height_rate)*limit
		if not visible_step.is_zero_approx():
			query.from = global_position
			query.to = global_position + visible_step
			query.collision_mask = preload("res://scripts/lamp_colors.gd").TARGET_MASK
			var lit := get_world_2d().direct_space_state.intersect_ray(query)
			if lit and lit.collider == light_target:
				var t := global_position.distance_to(lit.position)/visible_step.length()
				lit.position = ground + direction*limit*t
				hit = lit
	if not enemy and info.has("weapon") and Run.character=="photographer" and Run.chip_set(14):
		var photographer = get_tree().get_first_node_in_group("player")
		if photographer and photographer.get("sets"): photographer.sets.image_hit(self,ground,hit.position if hit else ground+step)
	if terrain and terrain.director and damage>0:
		if not enemy and terrain.director.mutations.live:
			terrain.director.mutations.shot(self,ground,hit.position if hit else ground+step,height)
		terrain.director.life.shot(ground,hit.position if hit else ground+step,height)
	if not hit.is_empty():
		var hit_distance := ground.distance_to(hit.position)
		var h_hit := height + height_rate * hit_distance
		var at: Vector2 = hit.position - Vector2(0.0, h_hit)    # back up to where it's drawn
		global_position = at
		var target: Object = hit.collider
		if target != null and not target.has_method("hit") and target.get_parent() != null:
			target = target.get_parent()
		var is_npc: bool = target != null and target.is_in_group("npc")
		if not enemy and is_npc and target.has_method("reflect_shot") and target.reflect_shot(self, h_hit):
			_retire()
			return
		if hit.collider is StaticBody2D and not hit.collider.is_in_group("breakable_barrel") and _bounce_wall(hit.normal, hit_distance, h_hit):
			return
		_impact(target, at, h_hit)
		# A character hit already emits its own material-specific contact.
		if not is_npc or not target.get("_impact_fx"):
			var sparks := Sparks.take(Sparks) as Sparks
			sparks.global_position = at
			sparks.direction = direction.bounce(hit.normal) if hit.normal != Vector2.ZERO else -direction
			sparks.color = color
			get_parent().add_child(sparks)
		if is_npc:
			seeking = null
			if info.get("pixel", false) and not info.has("bounced"):
				info.bounced = true
				_ricochet(target, at, .8 if Run.skill("bank_shot") else .5)
		if is_npc and ricochet > 0.0 and randf() < ricochet:
			_ricochet(target, at)
		if pierce > 0 and (is_npc or (enemy and target is PhysicsBody2D and target.is_in_group("player"))):
			seeking = null
			_traveled += hit_distance
			height = h_hit
			if _traveled >= max_distance:
				_retire()
				return
			pierce -= 1
			exclude.append(target.get_rid())
			for part in ["Hitbox", "FeetHitbox"]:
				var a = target.get_node_or_null(part)
				if a:
					exclude.append(a.get_rid())
			return
		_retire()
		return
	height += height_rate * distance
	if height_rate < 0.0 and height <= 3.0:
		# dropped all the way to the floor (shot down from up high and missed)
		if terrain and terrain.director:
			terrain.director.life.blast(ground+step,32.,0.)
		var sp := Sparks.take(Sparks) as Sparks
		sp.global_position = ground + step
		sp.direction = Vector2(-direction.x, -1.0).normalized()
		sp.color = color
		get_parent().add_child(sp)
		_retire()
		return
	global_position = ground + step - Vector2(0.0, height)
	_traveled += distance
	_tail = minf(_tail + distance, 90.0)
	if _traveled >= max_distance:
		_retire()
		return
	queue_redraw()


func _impact(target: Object, at: Vector2, _lift: float) -> void:
	if target != null and target.has_method("hit"):
		target.hit(damage, at, direction, info)


func _bounce_wall(_normal: Vector2, _distance: float, _height: float) -> bool:
	return false


func _draw() -> void:
	if info.has("mastery_shot"):
		preload("res://scripts/effects/mastery_fx.gd").shot(self,info.mastery_shot)
		return
	if info.get("pixel", false):
		for i in 4:
			draw_rect(Rect2(-i*15-10,-10,20,20),Color(color,1.0-i*.25))
		draw_rect(Rect2(-6,-6,12,12),Color.WHITE)
		return
	if info.get("stinger", false):
		draw_line(Vector2(-45,0),Vector2.ZERO,Color(color,.55),6)
		for side in [-1,1]:
			draw_circle(Vector2(-5,side*9),6,Color.CYAN)
		draw_circle(Vector2.ZERO,10,Color("#131638"))
		draw_rect(Rect2(-5,-8,6,16),Color.GOLD)
		return
	# Pointing along +x (the node is rotated to the travel direction).
	if _tail > 0 and (info.get("rupture", false) or storm):
		var r := 5.0 if storm else 12.0
		var tail := -_tail * (1.0 if storm else 1.7)
		var tint := color if storm else Color(1, 0.03, 0.14, 0.8)
		draw_colored_polygon([Vector2(tail, -r * 1.6), Vector2(0, -r), Vector2(r, 0),
			Vector2(0, r), Vector2(tail, r * 1.6), Vector2(tail * 0.5, 0)], tint)
		draw_line(Vector2(tail * 0.8, 0), Vector2.ZERO, Color.WHITE, r * 0.7, true)
		return
	if Graphics.effects == 0:
		draw_line(Vector2(-_tail,0),Vector2.ZERO,color,5.*width)
		return
	if info.has("weapon"):
		var start := Vector2(-_tail, 0)
		if Graphics.effects == 2:
			draw_line(start, Vector2.ZERO, Color(color, 0.22), 12.0 * width, true)
		draw_line(start * 0.9, Vector2.ZERO, color, 6.0 * width, true)
		draw_line(start * 0.6, Vector2.ZERO, color.lerp(Color.WHITE, 0.65), 2.5 * width, true)
		return
	draw_line(Vector2(-_tail, 0), Vector2.ZERO, Color(color, 0.55), 6.0 * width)
	draw_line(Vector2(-_tail * 0.6, 0), Vector2.ZERO, Color(1, 0.95, 0.9), 2.5 * width)


# Ricochet: a new bullet flies off from here toward the nearest other enemy.
func _ricochet(from_npc: Node, at: Vector2, factor := .6) -> void:
	var best: Node = null
	var best_d := 650.0
	for n in get_tree().get_nodes_in_group("npc"):
		if n == from_npc or n.get("dead") == true:
			continue
		if n.get("steam_hidden")==true:
			continue
		if info.get("pixel", false) and (n.get("_hijacked") == true or n.get("_hidden") == true):
			continue
		var d: float = n.global_position.distance_to(from_npc.global_position)
		if d < best_d:
			best_d = d
			best = n
	if best == null:
		return
	var b = take(get_script()) if _reserve else get_script().new()
	var ground: Vector2 = from_npc.global_position
	b.direction = (best.global_position - ground).normalized()
	b.speed = speed
	b.max_distance = best_d + 80.0
	b.damage = damage * factor
	b.color = color
	b.info = info.duplicate()
	b.info.ricocheted = true
	b.height = 100.0
	b.exclude = exclude.duplicate()
	b.exclude.append(from_npc.get_rid())
	for part in ["Hitbox", "FeetHitbox"]:
		var a = from_npc.get_node_or_null(part)
		if a:
			b.exclude.append(a.get_rid())
	get_parent().call_deferred("add_child", b)
	b.global_position = ground - Vector2(0, 100.0)
