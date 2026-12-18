extends "res://scripts/effects/portable_light.gd"
## The sweep and the landing circle use the same projected geometry for art and hits.
const HALF_ANGLE := .31
const FLIGHT := 1.5
var shoulder := -1
var heading := 0.
var mount_lift := 0.
var launch := Vector2.ZERO
var hp := 25.
var dark := 0.
var friendly := 0.
var override_left := 0.
var original := ""


func _ready() -> void:
	super._ready()
	original = colour
	if shoulder < 0:
		remove_from_group("light_fixture")
		_light.enabled = false
	else:
		_light.texture_scale = 2.6
	z_index = 1


func _process(_delta: float) -> void:
	pass


func _physics_process(delta: float) -> void:
	dark = maxf(0.,dark-delta)
	friendly = maxf(0.,friendly-delta)
	if override_left > 0:
		override_left -= delta
		if override_left <= 0:
			super.force_colour(original,0)
	if shoulder < 0:
		var before := _t
		_t += delta
		if before < FLIGHT and _t >= FLIGHT:
			_land()
		if _t >= FLIGHT+life:
			queue_free()
			return
	else:
		var actor = get_parent()
		mount_lift = actor.height
		_t = 6.-actor.flood_left
		if actor.dead or actor.flood_left <= 0:
			queue_free()
			return
	_light.enabled = is_lit()
	_light.position = zone_center()-global_position-Vector2.DOWN*mount_lift
	queue_redraw()


func _land() -> void:
	add_to_group("light_fixture")
	var target := Area2D.new()
	target.collision_layer = 8
	target.collision_mask = 0
	target.monitoring = false
	var shape := CollisionShape2D.new()
	shape.shape = CircleShape2D.new()
	shape.shape.radius = 27
	shape.scale.y = .5
	target.add_child(shape)
	add_child.call_deferred(target)
	var hero = get_tree().get_first_node_in_group("player")
	if hero and not hero.dead and covers(hero.global_position,hero.height):
		hero.hit(14.*Run.enemy_damage_mult(),hero.global_position-Vector2(0,hero.height+75),
			global_position.direction_to(hero.global_position),{"kind":"explosive","source_name":"Lamplighter"})


func is_lit() -> bool:
	return not is_queued_for_deletion() and dark <= 0 and hp > 0 and (shoulder >= 0 or _t >= FLIGHT)


func is_friendly() -> bool:
	return friendly > 0


func is_broken() -> bool:
	return not is_lit()


func switch_off(seconds: float) -> void:
	dark = maxf(dark,seconds)


func set_friendly(seconds: float) -> void:
	friendly = seconds


func force_colour(c: String, seconds: float) -> void:
	super.force_colour(c,seconds)
	override_left = seconds


func hit(damage: float, _point: Vector2, _dir: Vector2, info := {}) -> void:
	if shoulder >= 0 or not info.get("player",false) or hp <= 0:
		return
	hp -= damage
	if hp <= 0:
		get_tree().call_group("street_terrain","fixture_burst",global_position,mount_lift,colour,true)
		var hero = get_tree().get_first_node_in_group("player")
		if hero and hero.has_method("on_light_destroyed"):
			hero.on_light_destroyed(self)
		queue_free()


func axis() -> Vector2:
	return Vector2.from_angle(heading+(2*shoulder-1)*(.64+.55*cos(_t*TAU/3.)))


func covers(point: Vector2, lift := 0.) -> bool:
	if absf(lift-mount_lift) > 35:
		return false
	var d := (point-global_position)/ISO
	if d.length() > radius:
		return false
	return shoulder < 0 or (d.length() > 45 and absf(d.angle_to(axis())) <= HALF_ANGLE)


func zone_center() -> Vector2:
	return global_position if shoulder < 0 else global_position+axis()*radius*.6*ISO


func projected_center() -> Vector2:
	return zone_center()-Vector2.DOWN*mount_lift


func zone_points() -> Array:
	return [zone_center()]


func _draw() -> void:
	var c: Color = COLS[colour]
	var lift := Vector2.UP*mount_lift
	if shoulder >= 0:
		if not is_lit():
			return
		var source: Vector2 = get_parent().sprite.lamps[shoulder]+lift
		var points := PackedVector2Array()
		for i in 21:
			points.append(lift+axis().rotated(lerpf(-HALF_ANGLE,HALF_ANGLE,i/20.))*radius*ISO)
		draw_polyline(points,Color(c,.78),2.,true)
		for end in [points[0],points[-1]]:
			draw_line(source,end,Color(c,.48),1.6,true)
		# A triangle fan remains valid even when projected straight up-screen.
		for i in 20:
			var a := points[i]
			var b := points[i+1]
			if absf((a-source).cross(b-source)) > .1:
				draw_colored_polygon([source,a,b],Color(c,.09))
		points.append(lift)
		draw_colored_polygon(points,Color(c,.17))
		return
	var airborne := _t < FLIGHT
	if not airborne and not is_lit():
		c = Color("706379")
	draw_set_transform(lift,0,ISO)
	draw_circle(Vector2.ZERO,radius,Color(c,.16))
	draw_arc(Vector2.ZERO,radius,0,TAU,56,c,3,true)
	if airborne:
		draw_arc(Vector2.ZERO,radius,0,TAU*_t/FLIGHT,56,Color.WHITE,5,true)
	draw_set_transform(Vector2.ZERO,0,Vector2.ONE)
	if airborne:
		var f := _t/FLIGHT
		var p := launch.lerp(lift,f)+Vector2.UP*370*sin(f*PI)
		_glow(p,42,c)
		_star(p,13,Color.WHITE,_t*6)
	else:
		_foot(24,c,lift)
		draw_line(lift,lift+Vector2.UP*44,Color("19111e"),14)
		draw_line(lift+Vector2.UP*12,lift+Vector2.UP*42,c,8)
		_glow(lift+Vector2.UP*42,46,c)
		_lens(lift+Vector2.UP*42,11,c)
