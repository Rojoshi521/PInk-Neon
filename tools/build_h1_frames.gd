extends SceneTree
## Bake the Lumen guard's joint poses once, after importing henchman.png:
## godot --headless --path . --script res://tools/build_h1_frames.gd
## The runtime shares one texture and plays ordinary AnimatedSprite2D clips.

const ART := "res://art/h1/neon/"
const SHEET := preload("res://art/h1/neon/henchman.png")
const CANVAS := Vector2(640, 560)
const FEET := Vector2(320, 490) # Sprite.offset.y = -210
const DIRS := ["s", "se", "e", "ne", "n", "nw", "w", "sw"]
const CLIPS := { # samples, frames per second, loop
	"idle": [12, 5.0, true],
	"walk": [16, 16.0, true],
	"run": [16, 28.0, true],
	"aim_pistol": [12, 6.0, true],
	"aim_pistol_walk": [16, 17.0, true],
	"hurt": [6, 30.0, false],
	"hurt_aim": [6, 30.0, false],
	"down": [12, 26.0, false],
}

# Two rows each of relaxed and combat poses, followed by five sets of
# jackets, arms and legs. Pivots and crop lines are in source pixels.
const IDLE_X := [224, 674, 1103, 1542, 224, 665, 1111, 1547]
const AIM_X := [224, 648, 1076, 1530, 224, 666, 1107, 1552]
const FX := [Vector2(224,140), Vector2(783,135), Vector2(1257,124), Vector2(1703,125),
	Vector2(224,123), Vector2(504,125), Vector2(925,125), Vector2(1395,127)]
const BELT := [210, 579, 892, 1218, 1563]
const SHOULDER := [204, 540, 881, 1229, 1565]
const ELBOW := [199, 531, 882, 1233, 1569]
const HIP := [207, 543, 878, 1220, 1568]
const KNEE := [200, 527, 879, 1218, 1574]
const ANKLE := [197, 515, 867, 1214, 1576]
const RIG := 1774
const SCALE := 1.055

var direction: int
var view: int
var mirror: float
var forward: Vector2
var vertices: PackedVector2Array
var uvs: PackedVector2Array
var indices: PackedInt32Array
var effect: Vector2


func _initialize() -> void:
	if SHEET.get_size() != Vector2(1774, 2661):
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
		for action in CLIPS:
			var name: String = action + "_" + DIRS[d]
			var clip: Array = CLIPS[action]
			frames.add_animation(name)
			frames.set_animation_speed(name, clip[1])
			frames.set_animation_loop(name, clip[2])
			for i in clip[0]:
				var t: float = float(i) / (clip[0] if clip[2] else clip[0] - 1)
				frames.add_frame(name, _pose(action, t))
	var err := ResourceSaver.save(frames, ART + "h1_frames.res", ResourceSaver.FLAG_COMPRESS)
	print("Baked %d henchman animations (%s)" % [frames.get_animation_names().size(), error_string(err)])
	quit(err)


func _pose(action: String, t: float) -> MeshTexture:
	vertices.clear()
	uvs.clear()
	indices.clear()
	effect = Vector2.ZERO
	if action in ["idle", "aim_pistol", "hurt_aim"]:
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
	result.base_texture = SHEET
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
	var first := vertices.size()
	for corner in outline:
		vertices.append(FEET + at + ((corner - joint) * scale).rotated(angle))
		uvs.append(corner / SHEET.get_size())
	for i in Geometry2D.triangulate_polygon(outline):
		indices.append(first + i)


# Rounded, overlapping ends keep an elbow or knee covered as it bends.
func _cap(outline: PackedVector2Array, rect: Rect2, center: Vector2, top: bool) -> void:
	var radius := 32.0 if center.y >= RIG+800 else 42.0
	var start := PI if top else 0.0
	var inset := 17.0 if top else -17.0
	outline.append(Vector2(rect.position.x if top else rect.end.x, center.y + inset))
	for step in 11:
		outline.append(center + Vector2.from_angle(start + step * PI/10.0) * radius)
	outline.append(Vector2(rect.end.x if top else rect.position.x, center.y + inset))


# Underpaint with the black of the jacket outline at the pivot.
func _rim(at: Vector2, radius: float) -> void:
	var first := vertices.size()
	for i in 20:
		vertices.append(FEET + at + Vector2.from_angle(i*TAU/20) * radius)
		uvs.append(Vector2(210, RIG+122)/SHEET.get_size())
	for i in range(1,19):
		indices.append_array(PackedInt32Array([first, first+i, first+i+1]))


func _stand(aim: bool, t: float, hit: bool) -> void:
	var x: int = AIM_X[direction] if aim else IDLE_X[direction]
	var y := (887 if aim else 0) + (444 if direction >= 4 else 0)
	var ground := 425 if aim else 430
	var split := 232 if aim else 213
	var sole := Vector2(x, y + ground)
	var lift := Vector2.UP * (1.0 - cos(TAU * t)) * (1.2 if aim else 2.0)
	_part(Rect2(x-207, y+split-6, 414, 441-split), sole, Vector2.ZERO, 0, Vector2.ONE*SCALE)
	var belt := Vector2(x, y+split)
	var at := (belt-sole)*SCALE + lift
	var tilt := 0.0
	if hit:
		var recoil := sin(PI * pow(t, 0.62))
		tilt = -0.095 * forward.x * recoil
		at += Vector2(-6 * forward.x, 6) * recoil
	_part(Rect2(x-207, y+3, 414, split-3), belt, at, tilt, Vector2.ONE*SCALE)
	if aim:
		effect = (FX[direction] - Vector2(x, split)).rotated(tilt) * SCALE + at


func _move(action: String, t: float) -> void:
	var running := action == "run"
	var aiming := action == "aim_pistol_walk"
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
		var row := 887 + (444 if direction >= 4 else 0)
		var x: int = AIM_X[direction]
		_part(Rect2(x-207, row+3, 414, 244), Vector2(x,row+232), belt, 0, Vector2.ONE*SCALE)
		effect = (FX[direction] - Vector2(x,232)) * SCALE + belt
	else:
		var x: int = BELT[view]
		_part(Rect2(x-130, RIG+6, 260, 293), Vector2(x,RIG+269), belt, lean, Vector2(mirror,1)*0.94)
		if view == 0:
			_arm(belt, lean, -near, near_phase + 0.5, running, reacting, fold, recoil, false)
		_arm(belt, lean, near, near_phase, running, reacting, fold, recoil, true)


func _arm(belt: Vector2, lean: float, side: int, phase: float, run: bool, reacting: bool,
		fold: float, recoil: float, front: bool) -> void:
	var width: float = [91, 69, 6, 64, 94][view]
	var shoulder := belt + Vector2(width*side*mirror, -92).rotated(lean)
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
	var size := 0.88 if front or view in [0,4] else 0.83
	var flip := -1.0 if side == 1 and view in [0,4] else mirror
	var pivot := Vector2(SHOULDER[view], RIG+374)
	var joint := Vector2(ELBOW[view], RIG+444)
	var scale := Vector2(flip, 1) * size
	var elbow := shoulder + ((joint-pivot)*scale).rotated(a)
	var x: int = SHOULDER[view]
	_rim(elbow, 45 * size)
	_part(Rect2(x-72, RIG+317, 144, 132), pivot, shoulder, a, scale, Vector2.ZERO, joint)
	_part(Rect2(x-72, RIG+409, 144, 177), joint, elbow, b, scale, joint)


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
	var hip_width: float = [39, 30, 7, 30, 39][view]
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
	var flip := -1.0 if side == 1 and view in [0,4] else mirror
	var x: int = HIP[view]
	var a := Vector2(x, RIG+634)
	var b := Vector2(KNEE[view], RIG+724)
	var c := Vector2(ANKLE[view], RIG+807)
	_rim(knee, 39.5)
	_rim(ankle, 31.0)
	_part(Rect2(x-81, RIG+790, 162, 93), c, ankle, turn, Vector2(flip,1)*0.90, c)
	_segment(Rect2(x-71, RIG+599, 142, 117), a, b, hip, knee, flip, true)
	_segment(Rect2(x-71, RIG+695, 142, 125), b, c, knee, ankle, flip, false)


func _segment(rect: Rect2, a: Vector2, b: Vector2, start: Vector2, end: Vector2, flip: float, thigh: bool) -> void:
	var axis := end - start
	var length := clampf(axis.length()/(b.y-a.y), 0.48, 1.12)
	var scale := Vector2(flip*0.89, length)
	var angle := ((b-a)*scale).angle_to(axis)
	_part(rect, a, start, angle, scale, Vector2.ZERO if thigh else a, b)
