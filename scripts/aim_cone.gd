extends Node2D
## The reticle follows the mouse independently of the weapon and spread cone.
## Menus use the system pointer.
var player: Node
var reticle := Node2D.new()


func _ready() -> void:
	player = get_parent()
	var overlay := CanvasLayer.new()
	overlay.layer = 32
	add_child(overlay)
	overlay.add_child(reticle)
	reticle.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	reticle.hide()
	reticle.draw.connect(_draw_pointer)
	z_index = 2 # Keep the contact line readable against tall foreground art.
	hide()


# Four open neon sights keep the exact cast point and the target underneath
# readable against both black asphalt and a fully lit floor.
func _draw_pointer():
	if Run.mastery.worn(Run.character,Run.mastery.Slot.POINTER):
		preload("res://scripts/effects/mastery_fx.gd").reticle(reticle,Run.character)
		return
	var ink := Color("0a0619")
	for i in 4:
		var dir := Vector2.RIGHT.rotated(i*PI*.5)
		var side := dir.orthogonal()
		var color := Color("ff3198") if i%2==0 else Color("42faff")
		var bracket := PackedVector2Array([dir*10.-side*10.,dir*15.-side*5.,dir*15.+side*5.,dir*10.+side*10.])
		reticle.draw_polyline(bracket,ink,7.,true)
		reticle.draw_line(dir*10.,dir*24.,ink,7.,true)
		reticle.draw_polyline(bracket,color,3.,true)
		reticle.draw_line(dir*10.,dir*23.,color,3.,true)
		reticle.draw_line(dir*10.,dir*15.,Color.WHITE,2.,true)
	reticle.draw_circle(Vector2.ZERO,4.,ink,true,-1.,true)
	reticle.draw_circle(Vector2.ZERO,2.,Color.WHITE,true,-1.,true)


func _notification(what: int) -> void:
	# Paused nodes stop processing, so restore the pointer as the menu opens.
	if what == NOTIFICATION_PAUSED or what == NOTIFICATION_EXIT_TREE:
		hide()
		reticle.hide()
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _playing() -> bool:
	if player.dead:
		return false
	# Keep the workshop's tools clickable alongside the embedded playtest.
	var container := get_viewport().get_parent()
	if container is SubViewportContainer:
		return container.get_viewport().gui_get_hovered_control() == container
	# Between consecutive pickers the tree can briefly be unpaused.
	var director := get_tree().get_first_node_in_group("run_director")
	if director and "phase" in director:
		return director.phase in [director.Phase.FIGHT, director.Phase.CHEST]
	return true


func _process(_delta: float) -> void:
	var playing := _playing()
	reticle.visible = playing
	if playing: reticle.position = get_viewport().get_mouse_position()
	var mode := Input.MOUSE_MODE_HIDDEN if playing else Input.MOUSE_MODE_VISIBLE
	if Input.mouse_mode != mode:
		Input.mouse_mode = mode
	visible = playing and player.show_aim_cone and player.can_shoot()
	if not visible and not rays.is_empty():
		rays.clear()
		queue_redraw()


var profile := {}
var rays := PackedVector2Array() # angle, unobstructed distance on the floor
var query := PhysicsRayQueryParameters2D.new()
var indices := PackedInt32Array()


func _physics_process(_delta: float) -> void:
	if not visible or not player.can_shoot(): return
	profile = sector(player)
	rays = trace(profile)
	queue_redraw()


static func sector(player: Node) -> Dictionary:
	var muzzle: Vector2 = player.muzzle_position()
	var path: Dictionary = player.shot_path(muzzle)
	var dist: float = path.distance if path.distance>=40. else 300.
	var gun_range: float = player.weapon_range()
	var reach := minf(maxf(dist,120.),gun_range*.85)
	var tail := minf(reach+maxf(90.,reach*.3),gun_range)
	var projected: Vector2 = path.direction-Vector2.DOWN*path.rate
	return {"origin":player.global_position+muzzle,"dir":projected.normalized(),
		"spread":deg_to_rad(player.current_spread),"reach":reach,"tail":tail,"path":path}


# Sample only terrain on the flight path. Characters, rail lights, pickups
# and the supports under walkable decks never cut holes in the preview.
func trace(cone: Dictionary) -> PackedVector2Array:
	var path: Dictionary = cone.path
	var tail: float = cone.tail
	var spread: float = cone.spread
	var space := get_world_2d().direct_space_state
	query.from = path.floor
	query.collision_mask = 1
	query.collide_with_areas = true
	query.hit_from_inside = true
	query.exclude = [player.get_rid()]
	var samples := PackedVector2Array()
	# Even segment count guarantees a ray down the centre, even with tight aim.
	var steps := 2*clampi(ceili(spread*tail/12.),6,32)
	for i in steps+1:
		var angle := lerpf(-spread,spread,float(i)/steps)
		var ray := _cast(space,path.direction,angle,tail)
		if i>0:
			var left := samples[-1]
			var right := ray
			# Refine silhouette edges, preserving the open wedge past a corner.
			if absf(left.y-right.y)>32.:
				for j in 4:
					var mid := _cast(space,path.direction,(left.x+right.x)*.5,tail)
					if absf(mid.y-left.y)<absf(mid.y-right.y): left = mid
					else: right = mid
				if left.x>samples[-1].x: samples.append(left)
				if right.x<ray.x: samples.append(right)
		samples.append(ray)
	return samples


func _cast(space: PhysicsDirectSpaceState2D, heading: Vector2, angle: float, tail: float) -> Vector2:
	query.to = query.from+heading.rotated(angle)*tail
	var hit := space.intersect_ray(query)
	return Vector2(angle,tail if hit.is_empty() else query.from.distance_to(hit.position))


func _draw() -> void:
	if rays.is_empty() or not visible or player.weapon()=="": return
	var muzzle: Vector2 = profile.origin-player.global_position
	var c: Color = player.aim_cone_color
	var a: float = player.aim_cone_opacity
	var reach: float = profile.reach
	var tail: float = profile.tail
	var path: Dictionary = profile.path
	var vertices := PackedVector2Array([muzzle])
	var colors := PackedColorArray([Color(c,a)])
	# Reuse the fan topology while the ray count stays the same.
	var required := 9*(rays.size()-1)
	if indices.size()!=required:
		indices.resize(required)
		for i in rays.size()-1:
			var n := 3+2*i
			var offset := 9*i
			indices[offset] = 0
			indices[offset+1] = n-2
			indices[offset+2] = n
			indices[offset+3] = n-2
			indices[offset+4] = n-1
			indices[offset+5] = n
			indices[offset+6] = n
			indices[offset+7] = n-1
			indices[offset+8] = n+1
	var contact := PackedVector2Array()
	# One indexed fan with a fading outer strip. Clipped rays can have
	# zero-length tails, which a concave polygon triangulator can't handle.
	for i in rays.size():
		var ray := rays[i]
		var axis: Vector2 = path.direction.rotated(ray.x)-Vector2.DOWN*path.rate
		var near := muzzle+axis*minf(reach,ray.y)
		var far := muzzle+axis*ray.y
		var fade := 1.-clampf((ray.y-reach)/maxf(.01,tail-reach),0.,1.)
		vertices.append(near)
		vertices.append(far)
		colors.append(Color(c,a*.8))
		colors.append(Color(c,a*.8*fade))
		if i==0 or i==rays.size()-1:
			if ray.y>0.: draw_line(muzzle,near,Color(c,a*2.2),1.5,true)
			if ray.y>reach:
				draw_polyline_colors(PackedVector2Array([near,far]),PackedColorArray([Color(c,a*2.2),Color(c,a*2.2*fade)]),1.5,true)
		if ray.y>=tail-.01 or (i>0 and absf(ray.y-rays[i-1].y)>32.):
			_contact(contact,c,a)
			contact.clear()
		if ray.y<tail-.01 and ray.y>0.: contact.append(far)
	_contact(contact,c,a)
	RenderingServer.canvas_item_add_triangle_array(get_canvas_item(),indices,vertices,colors)


func _contact(points: PackedVector2Array, tint: Color, opacity: float) -> void:
	if points.size()<2 or points[0].distance_squared_to(points[-1])<.01: return
	draw_polyline(points,Color(tint,opacity*3.),6.,true)
	draw_polyline(points,Color(tint.lightened(.6),minf(1.,opacity*11.)),2.,true)
