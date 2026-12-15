@abstract
extends SceneTree
## Shared cutout animation for Lumen guards. Each build script registers the
## character's sheet pivots and draws the clothing at the computed joints.
const RIG := 1774 # Third panel in the stacked 1774 x 887 sheets
const CANVAS := Vector2(640, 560)
const FEET := Vector2(320, 490) # Sprite.offset.y = -210
const DIRS := ["s", "se", "e", "ne", "n", "nw", "w", "sw"]
const CLIPS := { # Original samples, frames per second, loop. Preserve their ratio.
	"idle": [60, 25.0, true],
	"walk": [48, 48.0, true],
	"run": [32, 56.0, true],
	"aim": [48, 24.0, true],
	"advance": [48, 51.0, true],
	"hurt": [12, 60.0, false],
	"hurt_aim": [12, 60.0, false],
	"down": [24, 52.0, false],
}

# The idle and aiming panels have the head baked into the jacket. Reuse the
# articulated head in every clip so its proportions stay constant on turns.
const NECK_HEIGHT := 319.0 # 102 world pixels at the guard scene scale
var head_centers: Array
var head_cut: int
var head_scale: Vector2
var head_base: int
var head_top: int
var head_width: int
var trace_jaw := false
var sheet: Texture2D
var idle_x: Array
var aim_x: Array
var fx: Array
var art_scale: float
var idle_split: int
var idle_ground := 430
var aim_split: int
var aim_ground: int
var advance_edges: Array
var shoulder_width: Array
var hip_widths: Array
var shoulder_height: float
var ink: Vector2
var elbow_radius: float
var knee_radius: float
var ankle_radius: float

var direction: int
var sample_index: int
var sample_count: int
var view: int
var mirror: float
var forward: Vector2
var vertices: PackedVector2Array
var uvs: PackedVector2Array
var indices: PackedInt32Array
var effect: Vector2


func _bake(output: String, aim_action: String, clips: Dictionary = CLIPS) -> void:
	if sheet.get_size() != Vector2(1774, 2661):
		push_error("Unexpected guard sheet size. Check the registration points.")
		quit(1)
		return
	var frames := SpriteFrames.new()
	frames.remove_animation("default")
	for d in DIRS.size():
		direction = d
		view = mini(d, 8 - d)
		mirror = -1.0 if d > 4 else 1.0
		forward = Vector2.DOWN.rotated(-d * PI / 4.0)
		for action in clips:
			var clip_id: String = action
			if action == "aim":
				clip_id = aim_action
			elif action == "advance":
				clip_id = aim_action + "_walk"
			var name: String = clip_id + "_" + DIRS[d]
			var clip: Array = clips[action]
			var count: int = 96 if action in ["idle","aim"] else 48
			if not clip[2]:
				count = clip[0]*2
			frames.add_animation(name)
			frames.set_animation_speed(name, clip[1]*count/clip[0])
			frames.set_animation_loop(name, clip[2])
			sample_count = count
			for i in count:
				sample_index = i
				var t: float = float(i) / (count if clip[2] else count - 1)
				frames.add_frame(name, _pose(action, t))
	var err := ResourceSaver.save(frames, output, ResourceSaver.FLAG_COMPRESS)
	print("Baked %d henchman animations (%s)" % [frames.get_animation_names().size(), error_string(err)])
	quit(err)


func _pose(action: String, t: float) -> MeshTexture:
	vertices.clear()
	uvs.clear()
	indices.clear()
	effect = Vector2.ZERO
	if action in ["idle", "aim", "hurt_aim"]:
		_stand(action != "idle", t, action == "hurt_aim")
	else:
		_move(action, t)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	# Keep culling stable even when the body is horizontal at the bottom of the screen.
	mesh.custom_aabb = AABB(Vector3(-FEET.x,-FEET.y,0),Vector3(CANVAS.x*2,CANVAS.y*2,1))
	var result := MeshTexture.new()
	result.base_texture = sheet
	result.image_size = CANVAS
	result.mesh = mesh
	if effect != Vector2.ZERO:
		result.set_meta("effect_origin", effect)
	return result


# Place a rigid part at its joint in feet-relative coordinates.
func _part(rect: Rect2, joint: Vector2, at: Vector2, angle: float, scale: Vector2,
		top := Vector2.ZERO, bottom := Vector2.ZERO) -> void:
	var outline := PackedVector2Array()
	if top == Vector2.ZERO:
		outline.append(rect.position)
		outline.append(Vector2(rect.end.x, rect.position.y))
	else:
		_cap(outline, rect, top, true)
	if bottom == Vector2.ZERO:
		outline.append(rect.end)
		outline.append(Vector2(rect.position.x, rect.end.y))
	else:
		_cap(outline, rect, bottom, false)
	_polygon(outline,joint,at,angle,scale)


func _polygon(outline: PackedVector2Array, joint: Vector2, at: Vector2, angle: float, scale: Vector2) -> void:
	var first := vertices.size()
	for corner in outline:
		vertices.append(FEET + at + ((corner - joint) * scale).rotated(angle))
		uvs.append(corner / sheet.get_size())
	for i in Geometry2D.triangulate_polygon(outline):
		indices.append(first + i)


# Rounded, overlapping ends keep an elbow or knee covered as it bends.
func _cap(outline: PackedVector2Array, rect: Rect2, center: Vector2, top: bool) -> void:
	var radius := elbow_radius
	if center.y >= RIG + 800:
		radius = ankle_radius
	elif center.y >= RIG + 600:
		radius = knee_radius
	var start := PI if top else 0.0
	var inset := 17.0 if top else -17.0
	outline.append(Vector2(rect.position.x if top else rect.end.x, center.y + inset))
	for step in 11:
		outline.append(center + Vector2.from_angle(start + step * PI/10.0) * radius)
	outline.append(Vector2(rect.end.x if top else rect.position.x, center.y + inset))


# Underpaint with the black of the jacket outline at the pivot.
func _rim(at: Vector2, radius: float, swatch := Vector2.ZERO) -> void:
	var uv := (ink if swatch == Vector2.ZERO else swatch) / sheet.get_size()
	var first := vertices.size()
	for i in 20:
		vertices.append(FEET + at + Vector2.from_angle(i*TAU/20) * radius)
		uvs.append(uv)
	for i in range(1,19):
		indices.append_array(PackedInt32Array([first, first+i, first+i+1]))


func _head(at: Vector2, angle: float, column: int) -> void:
	var x: int = head_centers[column]
	var pivot := Vector2(x,RIG+head_base)
	var size := head_scale*Vector2(mirror,1)
	var rect := Rect2(x-head_width,RIG+head_top,2*head_width,head_base-head_top)
	if not trace_jaw:
		_part(rect,pivot,at,angle,size)
		return
	# Follow the jaw over the raised jacket collar on the two close-cropped heads.
	var contour: Array = [
		[[-72,96],[-43,96],[-34,111],[0,127],[34,111],[43,96],[72,96]],
		[[-72,92],[-42,93],[-25,104],[20,126],[50,121],[72,112]],
		[[-72,92],[-28,97],[41,123],[72,122]],
		[[-72,88],[-12,91],[52,115],[72,114]],
		[[-72,94],[-35,97],[0,92],[35,97],[72,94]]
	][column]
	var outline := PackedVector2Array([rect.position,Vector2(rect.end.x,rect.position.y)])
	for i in range(contour.size()-1,-1,-1):
		outline.append(Vector2(x+contour[i][0],RIG+contour[i][1]))
	_polygon(outline,pivot,at,angle,size)


func _upper_body(x: int, row: int, edge: int, split: int, ground: int, at: Vector2, tilt: float) -> void:
	_part(Rect2(x-207,row+head_cut,414,edge-head_cut),Vector2(x,row+split),at,tilt,Vector2.ONE*art_scale)
	var neck := Vector2(0,(split-ground)*art_scale+NECK_HEIGHT)
	_head(at-neck.rotated(tilt),tilt,view)


func _stand(aim: bool, t: float, hit: bool) -> void:
	var x: int = aim_x[direction] if aim else idle_x[direction]
	var y := (887 if aim else 0) + (444 if direction >= 4 else 0)
	var ground := aim_ground if aim else idle_ground
	var split := aim_split if aim else idle_split
	var sole := Vector2(x, y + ground)
	var lift := Vector2.UP * (1.0 - cos(TAU * t)) * (1.2 if aim else 2.0)
	_part(Rect2(x-207, y+split-6, 414, 441-split), sole, Vector2.ZERO, 0, Vector2.ONE*art_scale)
	var belt := Vector2(x, y+split)
	var at := (belt-sole)*art_scale + lift
	var tilt := 0.0
	if hit:
		var recoil := sin(PI * pow(t, 0.62))
		tilt = -0.095 * forward.x * recoil
		at += Vector2(-6 * forward.x, 6) * recoil
	_upper_body(x,y,split,split,ground,at,tilt)
	if aim:
		effect = (fx[direction] - Vector2(x, split)).rotated(tilt) * art_scale + at


func _move(action: String, t: float) -> void:
	var running := action == "run"
	var aiming := action == "advance"
	var falling := action == "down"
	var reacting := falling or action == "hurt"
	var pulse := sin(TAU * 2.0 * t)
	var rise := -pulse * (10.0 if running else 4.0)
	var sway := sin(TAU * t) * (5.0 if running else 3.0)
	var belt := Vector2(sway * forward.y, -202.0 - rise)
	var lean := forward.x * (0.18 if running else 0.05)
	var fold := 0.0
	var recoil := 0.0
	if reacting:
		fold = smoothstep(0.18, 0.95, t) if falling else 0.0
		recoil = sin(pow(t, 0.62) * PI) * (1.0 - fold)
		belt = Vector2(-forward.x * 17.0 * recoil - mirror * fold * 41, -203 + recoil*7 + fold*137)
		lean = -forward.x * 0.18 * recoil - mirror * fold * 1.43
	elif aiming:
		belt.y += 6.0
	# Back arm, legs, jacket, then the foreground arm. The visible side
	# flips when he turns past profile.
	var near := 1 if view >= 3 else -1
	var near_phase := t if mirror > 0 else fposmod(t + 0.5, 1.0)
	if not aiming and view != 0:
		_arm(belt, lean, -near, near_phase + 0.5, running, reacting, fold, recoil, false)
	_leg(belt, -near, near_phase + 0.5, running, aiming, reacting, fold)
	_leg(belt, near, near_phase, running, aiming, reacting, fold)
	if aiming:
		_advance(belt, t)
	else:
		_jacket(belt, lean, t, running, reacting)
		if view == 0:
			_arm(belt, lean, -near, near_phase + 0.5, running, reacting, fold, recoil, false)
		_arm(belt, lean, near, near_phase, running, reacting, fold, recoil, true)


func _advance(belt: Vector2, _t: float) -> void:
	var row := 887 + (444 if direction >= 4 else 0)
	var x: int = aim_x[direction]
	_upper_body(x,row,advance_edges[direction],aim_split,aim_ground,belt,0)
	effect = (fx[direction] - Vector2(x,aim_split)) * art_scale + belt


func _arm(belt: Vector2, lean: float, side: int, phase: float, run: bool, reacting: bool,
		fold: float, recoil: float, front: bool) -> void:
	var width: float = shoulder_width[view]
	var shoulder := belt + Vector2(width*side*mirror, -shoulder_height).rotated(lean)
	var swing := cos(TAU * phase + 0.28)
	var upper := swing * (0.87 if run else 0.39) + (0.30 if run else 0.08)
	var lower := upper - (1.28 if run else 0.26)
	if reacting:
		upper = 0.12 + recoil * 0.45 - fold * (0.6 if front else -0.48) * mirror
		lower = upper - 0.38 - recoil * 0.3
	# Project the arm swing onto the viewing plane. When approaching the
	# camera the bent forearm comes across his chest.
	var spread := side * mirror
	var a := upper * forward.x + lean - 0.11 * spread * absf(forward.y)
	var b := lower * forward.x + lean + absf(forward.y)*spread*(0.06 + maxf(0,-lower)*0.50)
	_sleeve(shoulder, side, front, a, b)


func _leg(belt: Vector2, side: int, phase: float, run: bool, aim: bool, reacting: bool, fold: float) -> void:
	# The support foot moves backward at the matching world speed. During
	# flight both feet can leave the floor. Walkers alternate support.
	phase = fposmod(phase, 1.0)
	var contact := 0.375 if run else 0.5
	var swing := maxf(0.0, (phase-contact)/(1.0-contact))
	var stride := 67.0 if run else (50.0 if aim else 56.25)
	var travel := stride * (1.0-2.0*phase/contact) if phase <= contact else -stride * cos(PI*swing)
	# Follow through at toe-off, then reach a little past contact before
	# the next foot plant instead of snapping from backward to forward.
	travel -= sin(TAU*swing) * (41.0 if run else 10.0)
	var lift := sin(PI*swing) * (65.0 if run else 22.0)
	var turn := sin(TAU*swing) * (0.39 if run else 0.16) * forward.x
	if reacting:
		travel = 0.0
		lift = 0.0
		turn = 0.0
	var hip_width: float = hip_widths[view]
	var lateral := side * mirror
	var hip := belt + Vector2(hip_width*lateral, 0).rotated(-mirror * fold * 1.43)
	var ankle := Vector2((hip_width + 5)*lateral, -59.0-lift)
	ankle.x += travel * forward.x
	ankle.y += travel * forward.y * 0.37
	if reacting:
		ankle.x += 16.0*lateral + mirror*fold*99.0
		ankle.y += fold*15
		turn = -mirror*fold*0.87
	# Two-link knee in the sagittal plane, then foreshorten in the front
	# and rear views. Keep the boot independent of the shin.
	var span := Vector2(travel, -59.0-lift-hip.y)
	var bend := sqrt(maxf(0.0, 80.0*80.0 - span.length_squared()*0.25))
	var knee := (hip + ankle)*0.5
	var perpendicular := Vector2(span.y,-span.x).normalized()
	knee += Vector2(forward.x*perpendicular.x, perpendicular.y)*bend*(1.0-fold)
	knee.y = lerpf(knee.y, (hip.y + ankle.y) * 0.5, absf(forward.y))
	knee.x += lateral * absf(forward.y) * (4.0+lift*0.06) - 7*mirror*fold
	knee.y += 18.0*fold
	_trousers(hip, knee, ankle, turn, side)


func _segment(rect: Rect2, a: Vector2, b: Vector2, start: Vector2, end: Vector2, flip: float, thigh: bool) -> void:
	var axis := end - start
	var length := clampf(axis.length()/(b.y-a.y), 0.48, 1.12)
	var scale := Vector2(flip*0.89, length)
	var angle := ((b-a)*scale).angle_to(axis)
	_part(rect, a, start, angle, scale, Vector2.ZERO if thigh else a, b)


@abstract func _jacket(belt: Vector2, lean: float, t: float, running: bool, reacting: bool) -> void
@abstract func _sleeve(shoulder: Vector2, side: int, front: bool, a: float, b: float) -> void
@abstract func _trousers(hip: Vector2, knee: Vector2, ankle: Vector2, turn: float, side: int) -> void
