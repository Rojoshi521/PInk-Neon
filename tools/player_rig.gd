extends SceneTree
## Shared 8-way cutout rig. The character-specific builders supply the panel
## anchors, silhouette outlines and attachment points for their own drawings.
const PANEL := Vector2(1774,887)
const FEET := Vector2(280,450)
const DIR := ["s","se","e","ne","n","nw","w","sw"]
const ACTIONS := ["idle","walk","crouch","aim_pistol","aim_rifle","run_unarmed","run","run_rifle"]

var lights: Dictionary
var hems: Dictionary
var hands_xy: Array
var shoulder_seams := [60,49,8,39,56]
var shoe_length := 115
var sleeve_length := 145
var shoulder_height := 238
var ink := Vector2(94,94)
var fabric := Vector2(88,135)
var atlas: Texture2D
var frames := SpriteFrames.new()
var direction: int
var view: int
var sign_x: float
var forward: Vector2
var action: String
var anchor: Vector2
var origin: Vector2
var distance_scale: float
var running: bool
var moving: bool
var phase: float
var body: Vector2
var vertices := PackedVector2Array()
var uvs := PackedVector2Array()
var indices := PackedInt32Array()


func _bake(art: String, centers: Array, soles: Array, fx: Dictionary,
		outlines: Dictionary, fists: Array) -> void:
	lights = fx
	hems = outlines
	hands_xy = fists
	atlas = load(art + ".png")
	if not atlas or atlas.get_size() != PANEL * 3:
		push_error("Expected a 3 by 3 player atlas")
		quit(1)
		return
	frames.remove_animation("default")
	for d in DIR.size():
		direction = d
		view = mini(d, 8-d)
		sign_x = -1.0 if d > 4 else 1.0
		forward = Vector2.DOWN.rotated(-d * PI / 4)
		for sheet in ACTIONS.size():
			action = ACTIONS[sheet]
			anchor = Vector2(centers[sheet][d], soles[sheet][d])
			origin = Vector2(sheet % 3, sheet / 3) * PANEL + Vector2(0, 444 if d >= 4 else 0)
			running = action.begins_with("run")
			distance_scale = _scale_for_pose()
			if running:
				_clip(action.replace("run", "dash"), 10, 60, false)
				_clip(action, 16, 32, true)
			elif action == "walk":
				_clip(action, 16, 26, true)
			else:
				_clip(action, 48, 20, false)
				if action != "idle":
					_clip(action + "_walk", 32 if action == "crouch" else 16, 38 if action == "crouch" else 22, true)
	var err := ResourceSaver.save(frames, art.get_base_dir() + "/player_frames.res", ResourceSaver.FLAG_COMPRESS)
	print("Baked %d animations in %s (%s)" % [frames.get_animation_names().size(), art, error_string(err)])
	quit(err)


func _scale_for_pose() -> float:
	if action == "walk":
		return .74
	return .78 if action == "crouch" else 1.04


func _clip(name: String, original_count: int, fps: int, steps: bool) -> void:
	# Keep authored cycle lengths, including the distinct crouch-walk cadences.
	var count := 48 if steps else (20 if running or name=="attack" else 96)
	var clip: String = name + "_" + DIR[direction]
	frames.add_animation(clip)
	frames.set_animation_speed(clip, float(fps) * count / original_count)
	frames.set_animation_loop(clip, not name.begins_with("dash"))
	moving = steps
	for i in count:
		phase = float(i) / count
		vertices.clear()
		uvs.clear()
		indices.clear()
		_pose()
		var data := []
		data.resize(Mesh.ARRAY_MAX)
		data[Mesh.ARRAY_VERTEX] = vertices
		data[Mesh.ARRAY_TEX_UV] = uvs
		data[Mesh.ARRAY_INDEX] = indices
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data)
		# Canvas culling can use the mesh bounds before the sprite's draw
		# offset. Include the foot-relative pose so low poses stay visible
		# near the bottom of a viewport.
		var bounds := mesh.get_aabb()
		mesh.custom_aabb = bounds.merge(AABB(bounds.position - Vector3(FEET.x, FEET.y, 0), bounds.size))
		var tex := MeshTexture.new()
		tex.base_texture = atlas
		tex.mesh = mesh
		tex.image_size = Vector2(560,480)
		if action in lights:
			var p: Array = lights[action][direction]
			tex.set_meta("effect_origin", _place(Vector2(p[0],p[1])))
		frames.add_frame(clip, tex)

# Positions in the atlas' final panel, ordered by angle and then limb.
const HIP_X := [94,244,445,600,807,961,1164,1316,1522,1678]
const KNEE_X := [88,251,433,596,794,957,1154,1319,1526,1681]
const SHOE_X := [90,248,435,589,789,951,1150,1315,1517,1681]
const SLEEVE_X := [94,250,442,603,803,962,1156,1318,1518,1679]
const PARTS := PANEL * 2


func _pose() -> void:
	var pulse := sin(TAU*phase)
	if moving:
		var lift := 13.0 if running else (4.0 if action == "crouch" else 7.0)
		body = Vector2(4.0 * pulse * forward.y, -lift * pulse * pulse)
	elif running: # dash
		body = Vector2(0, -13*sin(PI*phase))
	else:
		body = Vector2(0, -1.6*(1.0-cos(TAU*phase)))
	var near := 1 if direction <= 4 else -1
	if view == 4:
		near = -1
	if moving and action != "crouch":
		if action == "walk" and view != 0:
			_arm(-near)
		var pelvis := body + Vector2(0, -154 if running else -164)
		_oval(pelvis,Vector2(47+19*absf(forward.y),42),ink)
		_oval(pelvis,Vector2(43+19*absf(forward.y),38),fabric)
		_leg(-near)
		_leg(near)
	_panel()
	if action == "walk":
		if view == 0:
			_arm(-near)
		_arm(near)


# Both planted feet move back at ground speed. At toe-off the trailing leg
# folds under the hip, then reaches forward with a level sole for contact.
func _leg(side: int) -> void:
	var t := fposmod(phase + (.5 if side < 0 else 0.0), 1.0)
	var contact := .33 if running else .5
	var swing := maxf(0,(t-contact)/(1-contact))
	var reach := 107.0 if running else (77.0 if action == "walk" else 46.0)
	var travel := reach * (1-2*t/contact) if t < contact else -reach*cos(PI*swing)
	var lift := sin(PI*swing) * (70 if running else 25)
	var spread := 32.0 if action == "walk" or running else 42.0
	var hip_y := -154.0 if running else -164.0
	var hip := Vector2(-side*spread*forward.y, hip_y) + body
	var ankle := Vector2(-side*(spread+6)*forward.y + forward.x*travel, -54-lift + travel*forward.y*.25)
	var turn := forward.x * sin(TAU*swing) * (.69 if running else .25)
	var span := Vector2(travel, -54-lift-hip.y)
	var length := 73.0 if running else 65.0
	var bend := sqrt(maxf(0.0, length*length - span.length_squared()*.25))
	var knee := (hip+ankle)*.5 + Vector2(forward.x*span.y,-span.x*absf(forward.x)).normalized()*bend*absf(forward.x)
	knee.x -= side * forward.y * (5+lift*.12)
	var i := 2*view + (0 if side == 1 else 1)
	var a := Vector2(HIP_X[i],143)
	var b := Vector2(KNEE_X[i],246)
	var c := Vector2(SHOE_X[i],350)
	_oval(hip,Vector2.ONE*34,ink)
	_oval(knee,Vector2.ONE*40,ink)
	_oval(knee,Vector2.ONE*35,fabric)
	_oval(ankle,Vector2.ONE*26,ink)
	_piece(a,b-a,hip,knee-hip, .55, 53, 0, 49)
	_piece(b,c-b,knee,ankle-knee, .55, 49, 0, 10)
	_piece(c,Vector2.DOWN*shoe_length,ankle,Vector2.DOWN.rotated(turn)*56, .59, 19, 0, 0)


func _arm(side: int) -> void:
	var i := 2*view + (0 if side == 1 else 1)
	var s := Vector2(SLEEVE_X[i],613)
	var e := Vector2(SLEEVE_X[i],700)
	var swing := side*cos(TAU*phase-.16)
	var offset := -side*forward.y
	var seam: float = shoulder_seams[view]
	var shoulder := body + Vector2(-side * (seam if view < 3 else -seam), -shoulder_height)
	var elbow := shoulder + Vector2(offset*13+forward.x*(-26*swing-6),50)
	var hand := elbow + Vector2(forward.x*(13-42*swing)-offset*(12-10*swing),59-15*absf(swing)+9*forward.y*swing)
	_oval(elbow,Vector2.ONE*30,ink)
	_piece(s,e-s,shoulder,elbow-shoulder,.55,48,0,51)
	_piece(e,Vector2.DOWN*sleeve_length,elbow,hand-elbow,.55,55,0,0)


# Underpaint joints with ink or fabric from the same sheet.
func _oval(at: Vector2, radii: Vector2, swatch: Vector2) -> void:
	var first := vertices.size()
	for j in 20:
		vertices.append(FEET + at + radii*Vector2.from_angle(TAU*j/20))
		uvs.append((PARTS+swatch)/atlas.get_size())
	for j in range(1,19):
		indices.append_array(PackedInt32Array([first,first+j,first+j+1]))


# Rigid limb sections with round overlapping ends. Their shared pivots
# let a toe, knee or elbow rotate without distorting the adjacent joint.
func _piece(a: Vector2, axis: Vector2, p: Vector2, span: Vector2, width: float,
		cap: int, before: int, after: int) -> void:
	var shoe := a.y == 350
	var half := 71 if a.y > 500 else 76
	var left := -half
	var right := 101 if shoe and view in [1,2,3] else half
	if shoe and view in [1,2,3]:
		left = -61
	var length := axis.y
	var outline := PackedVector2Array()
	if before > 0:
		outline.append(Vector2(left,-before))
		outline.append(Vector2(right,-before))
	else:
		outline.append(Vector2(left,13))
		for j in 11:
			outline.append(Vector2.from_angle(PI+j*PI/10)*cap)
		outline.append(Vector2(right,13))
	if after > 0:
		outline.append(Vector2(right,length-13))
		for j in 11:
			outline.append(Vector2(axis.x,length)+Vector2.from_angle(j*PI/10)*after)
		outline.append(Vector2(left,length-13))
	else:
		outline.append(Vector2(right,length+2))
		outline.append(Vector2(left,length+2))
	var scale := Vector2(width*sign_x,clampf(span.length()/length,.36,.81))
	var rotation := (axis*scale).angle_to(span)
	var first := vertices.size()
	for uv in outline:
		vertices.append(FEET + p + (uv*scale).rotated(rotation))
		uvs.append((PARTS + a + uv) / atlas.get_size())
	for idx in Geometry2D.triangulate_polygon(outline):
		indices.append(first+idx)


# Moving cloth and accessories follow the torso with their own delays. Keep the
# face, hands and contact foot stable. Only the loose ends catch the wind.
func _place(p: Vector2) -> Vector2:
	var pos := (p - anchor) * distance_scale
	var angle := phase * TAU
	var depth := absf(forward.y)
	var x := pos.x
	var y := p.y * (.71 if action == "walk" else 1.0)
	var side := smoothstep(46,116,absf(x))
	var hair := (1-smoothstep(110,163,y)) * maxf(side,1-smoothstep(30,75,y))
	var hem := smoothstep(215,320,y) * side
	var accessory := (1-smoothstep(36,78,absf(y-237))) * (1-smoothstep(58,105,absf(x)))
	if not moving:
		var weight := 1.0 - smoothstep(274,389,y)
		pos += body * (1.0 if running else weight)
		if not running:
			hem *= 1-smoothstep(333,380,y)
	else:
		pos += body
		if action == "run_unarmed":
			var hands: Array = hands_xy[direction]
			var pump := Vector2(14*sign_x, 13) * cos(angle-.25)
			for i in [0, 2]:
				var d := p.distance_to(Vector2(hands[i],hands[i+1]))
				pos += pump * (1.0 - smoothstep(25,89,d))
				pump = -pump
		if action == "crouch":
			var left := 1.0-smoothstep(-18,18,x)
			var step := lerpf(-1,1,left) * cos(angle)
			var toe := smoothstep(309,389,y)
			pos += (Vector2(forward.x*22*step, forward.y*step*6-10*maxf(0,sin(angle)*(2*left-1))) - body)*toe
			hem = 0
	if action == "crouch":
		hem = 0
		accessory = 0
	var beat := angle*(2 if moving else 1)
	var energy := (1.55 if running else 1.0) if moving else (2.1 if running else .32)
	var wind := -forward.x if absf(forward.x) > .1 else .35
	pos += Vector2(wind*4*sin(beat-.95), 5*cos(beat-.75))*hair*energy
	pos += Vector2(5*signf(x)*cos(beat-1.3),6*sin(beat-.9))*hem*energy
	pos += Vector2(4*sin(angle)*depth,4*cos(beat-.6))*accessory*energy
	return pos

func _panel() -> void:
	var col := direction % 4
	var left := floorf(col * PANEL.x/4) + 3
	var right := floorf((col+1) * PANEL.x/4) - 3
	var bottom := 441.0
	var edge: Array = []
	if moving and action in hems:
		edge = hems[action][direction]
		bottom = edge[1]
	var contour := [left,bottom] + edge
	contour.append_array([right,contour[-1]])
	# Each vertical strip ends on the coat outline. Use extra vertices at
	# the hair tips and cuffs so motion there leaves the face unaffected.
	var first := vertices.size()
	const ROWS := 15
	for k in range(2,contour.size(),2):
		var a := Vector2(contour[k-2],contour[k-1])
		var b := Vector2(contour[k],contour[k+1])
		var n := ceili((b.x-a.x)/32)
		for j in range(0 if k == 2 else 1,n+1):
			var stop := a.lerp(b,float(j)/n)
			for r in ROWS+1:
				var p := Vector2(stop.x,lerpf(2,stop.y,float(r)/ROWS))
				var i := vertices.size()
				vertices.append(FEET + _place(p))
				uvs.append((origin + p) / atlas.get_size())
				if r > 0 and i > first + ROWS+1:
					var prev := i-ROWS-1
					indices.append_array(PackedInt32Array([prev-1,i-1,i,prev-1,i,prev]))
