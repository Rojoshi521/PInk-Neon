extends SceneTree
## Bake the player cutout rig into ordinary SpriteFrames. Run after importing the sheets:
##   godot --headless --path . --script res://tools/build_neon_frames.gd
## Frames share the sheet textures, including the ones copied into trails and decoys.

const ART := "res://art/protagonist/neon/"
const OUTPUT := ART + "player_frames.res"
const CANVAS := Vector2(560, 480)
const FEET := Vector2(280, 450) # matches the -210 offset on Sprite
const DIRECTIONS := ["nw", "n", "ne", "e", "sw", "s", "se", "w"]
const FACING := [Vector2(-1,-1), Vector2.UP, Vector2(1,-1), Vector2.RIGHT,
	Vector2(-1,1), Vector2.DOWN, Vector2(1,1), Vector2.LEFT]
const CYCLE := 48

# Registration points in sheet pixels. X is under the pelvis, Y on the ground
# between the soles.
const RUN := [[230,427], [661,427], [1076,427], [1516,425], [266,870], [666,874], [1070,870], [1576,862]]
# Start separate leg movement only below the gap in each silhouette.
# Empty entries indicate that the nearer leg hides the other.
const RUN_SPLITS := [[209,332], [], [1104,332], [1510,332], [303,769], [], [1035,766], [1564,776]]
const SPLITS := {
	"walk": [[214,384], [], [1107,387], [1564,363], [241,820], [661,819], [1087,819], [1562,805]],
	"crouch": [[264,370], [664,358], [1054,370], [], [188,791], [662,790], [1076,806], []],
	"aim_pistol": [[251,344], [650,337], [1069,341], [1500,346], [252,783], [651,777], [1060,778], [1579,788]],
	"aim_rifle": [[247,344], [648,339], [1060,339], [1500,346], [249,783], [651,777], [1053,778], [1575,788]],
}
const ANCHORS := {
	"walk": [[224,425], [666,420], [1104,425], [1559,425], [233,865], [663,863], [1101,865], [1559,865]],
	"idle": [[232,422], [670,423], [1095,420], [1540,420], [222,865], [665,871], [1100,866], [1535,866]],
	"aim_pistol": [[250,426], [650,428], [1070,423], [1503,425], [251,867], [654,870], [1065,863], [1576,866]],
	"aim_rifle": [[246,425], [650,426], [1063,423], [1500,425], [249,864], [654,869], [1055,862], [1571,863]],
	"crouch": [[255,411], [664,411], [1056,411], [1497,410], [192,844], [664,846], [1084,841], [1595,845]],
	"run": RUN, "run_unarmed": RUN, "run_rifle": RUN,
}

# Effect origins in the same sheet coordinates as the artwork. North is hidden
# by his head, so its flash is drawn behind him.
const TIPS := {
	"aim_pistol": [[76,149], [650,145], [1241,135], [1688,168], [103,630], [659,649], [1204,670], [1386,620]],
	"aim_rifle": [[29,142], [650,150], [1260,132], [1744,174], [50,634], [658,660], [1248,676], [1319,636]],
}

var frames := SpriteFrames.new()


func _initialize() -> void:
	frames.remove_animation("default")
	for action in ANCHORS:
		var sheet := load(ART + action + ".png") as Texture2D
		if sheet == null or sheet.get_size() != Vector2(1774, 887):
			push_error("Expected a 1774 x 887 sheet for " + action + ". Check the registration points.")
			quit(1)
			return
		for index in DIRECTIONS.size():
			_add_pose(sheet, action, index)
	var err := ResourceSaver.save(frames, OUTPUT, ResourceSaver.FLAG_COMPRESS)
	print("Baked %d player animations (%s)" % [frames.get_animation_names().size(), error_string(err)])
	quit(err)


func _add_pose(sheet: Texture2D, action: String, index: int) -> void:
	var suffix: String = "_" + DIRECTIONS[index]
	var anchor: Array = ANCHORS[action][index]
	var pivot := Vector2(anchor[0], anchor[1])
	var col := index % 4
	var row := index / 4
	var cuts := [0, 444, 887, 1330, 1774]
	if action == "aim_rifle" and row == 1:
		cuts[3] = 1288 # the left-facing pose extends beyond its grid slot
	var rect := Rect2(cuts[col], row * 443, cuts[col+1] - cuts[col], 443)
	var running := action.begins_with("run")
	var still := action.replace("run", "dash") if running else action
	var moving := action if running or action == "walk" else action + "_walk"
	var tip := Vector2.ZERO
	if TIPS.has(action):
		var pt: Array = TIPS[action][index]
		tip = Vector2(pt[0], pt[1]) - pivot
	if action != "walk":
		frames.add_animation(still + suffix)
		var count := 20 if running else 96
		frames.set_animation_loop(still+suffix,not running)
		frames.set_animation_speed(still+suffix,120 if running else 40)
		for i in count:
			frames.add_frame(still+suffix,_pose(sheet,rect,pivot,index,tip,action,-1,float(i)/count))
	if action == "idle":
		return
	frames.add_animation(moving + suffix)
	# The original 36-sample cycles had different durations for each gait.
	var original_rate := 72. if running else (39. if action == "crouch" else 54.)
	frames.set_animation_speed(moving + suffix, CYCLE * original_rate / 36.)
	for i in CYCLE:
		frames.add_frame(moving + suffix, _pose(sheet, rect, pivot, index, tip, action, i))


func _pose(sheet: Texture2D, rect: Rect2, pivot: Vector2, index: int, tip: Vector2,
		action: String, frame: int, rest := 0.) -> MeshTexture:
	var rig := Rig.new()
	rig.sheet = sheet
	rig.pivot = pivot
	rig.mirror = action == "crouch" and index == 4 # both front diagonals look right
	var box := Rect2(rect.position - pivot, rect.size)
	var body := Vector2.ZERO
	if frame < 0:
		if action.begins_with("run"):
			var drive := sin(PI*rest)
			body = Vector2(FACING[index].x*21.,-13.)*drive
			rig.panel(box,body,Vector2(0,-9.*drive))
		else:
			var breath := Vector2(0,-2.6*(1.-cos(TAU*rest)))
			rig.panel(box,breath,Vector2.ZERO)
			body = breath*clampf(-tip.y/float(pivot.y-rect.position.y),0.,1.)
	else:
		var joint: Array = SPLITS.get(action, RUN_SPLITS)[index]
		var direction: Vector2 = FACING[index].normalized()
		if rig.mirror:
			direction.x *= -1
		body = rig.step(box, action, TAU * frame / CYCLE, joint, direction)
	var texture := rig.texture()
	if tip != Vector2.ZERO:
		texture.set_meta("effect_origin", tip + body)
	return texture


class Rig:
	var sheet: Texture2D
	var pivot: Vector2
	var mirror: bool
	var vertices := PackedVector2Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()

	func panel(area: Rect2, top: Vector2, bottom: Vector2, hinge := Vector2.INF, hip := Vector2.ZERO) -> void:
		var start := vertices.size()
		for corner in [area.position, Vector2(area.end.x, area.position.y), area.end, Vector2(area.position.x, area.end.y)]:
			uvs.append((pivot + corner) / sheet.get_size())
			var offset: Vector2 = top if corner.y == area.position.y else bottom
			if corner == hinge:
				offset = hip
			var pos: Vector2 = corner + offset
			if mirror:
				pos.x *= -1
			vertices.append(FEET + pos)
		for i in [0, 1, 2, 0, 2, 3]:
			indices.append(start + i)

	# The running silhouettes have long, nearly horizontal boots. Rotate each
	# leg from the hip so the visible tread keeps its shape through the stride.
	func running_leg(box: Rect2, hip: float, split: Vector2, side: float, body: Vector2, angle: float) -> void:
		var x := box.position.x if side < 0 else split.x
		var w := split.x - x if side < 0 else box.end.x - split.x
		var start := vertices.size()
		panel(Rect2(x, hip, w, split.y - hip), body, body)
		panel(Rect2(x, split.y, w, box.end.y - split.y), body, body)
		var center := FEET + body + split
		for v in range(start + 2, vertices.size()):
			vertices[v] = center + (vertices[v] - center).rotated(angle)

	func step(box: Rect2, action: String, phase: float, joint: Array, direction: Vector2) -> Vector2:
		var run := action.begins_with("run")
		var low := action == "crouch"
		var stride := 34.0 if run else (9.0 if low else 19.0)
		var rise := 19.0 if run else (4.0 if low else 8.0)
		# One weight transfer per footfall. The head, torso and hands stay rigid.
		var body := Vector2(sin(phase) * stride * 0.14, -rise * pow(sin(phase), 2))
		if joint.is_empty():
			# A foreshortened boot is one piece, even where it crosses the centerline.
			var knee := -87.0 if run else (-45.0 if low else -64.0)
			var lift := Vector2(sin(phase) * stride * 0.6, body.y * 1.35)
			panel(Rect2(box.position, Vector2(box.size.x, knee - 60 - box.position.y)), body, body)
			panel(Rect2(box.position.x, knee - 60, box.size.x, 60), body, lift)
			panel(Rect2(box.position.x, knee, box.size.x, box.end.y - knee), lift, lift)
			return body

		var split := Vector2(joint[0], joint[1]) - pivot
		var hip := split.y - (52.0 if run else 26.0)
		panel(Rect2(box.position, Vector2(box.size.x, hip - box.position.y)), body, body)
		for side: float in [-1.0, 1.0]:
			if run:
				var swing_angle := direction.x * sin(phase) * 0.18 + side * 0.06 * sin(phase * 2)
				running_leg(box, hip, split, side, body, swing_angle)
				continue
			var x := box.position.x if side < 0 else split.x
			var w := split.x - x if side < 0 else box.end.x - split.x
			# In contact the foot travels against movement. On the return it lifts
			# under the knee. Shorten the stride in the receding axis of the view.
			var swing := maxf(0.0, -side * sin(phase))
			var travel := Vector2(direction.x, direction.y * 0.30) * (side * stride * cos(phase))
			var foot := travel + Vector2.UP * (swing * rise * 1.7)
			var knee := body.lerp(foot, 0.34) + Vector2(direction.x, -0.4) * swing * rise * 0.36
			var ankle := split.y * 0.48
			# Keep the two inside vertices together above the gap, then articulate
			# each shin independently, with rigid boots below the ankle.
			panel(Rect2(x, hip, w, split.y - hip), body, knee, split, body)
			panel(Rect2(x, split.y, w, ankle - split.y), knee, foot, split, body)
			panel(Rect2(x, ankle, w, box.end.y - ankle), foot, foot)
		return body

	func texture() -> MeshTexture:
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = vertices
		arrays[Mesh.ARRAY_TEX_UV] = uvs
		arrays[Mesh.ARRAY_INDEX] = indices
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		var result := MeshTexture.new()
		result.base_texture = sheet
		result.image_size = CANVAS
		result.mesh = mesh
		return result
