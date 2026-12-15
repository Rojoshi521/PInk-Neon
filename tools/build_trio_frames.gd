extends "res://tools/player_rig.gd"
## Run headless after importing art/trio. Source rows: rest, two strides, strike.
const ROOT := "res://art/trio/"
const SOLES := {
	"swarm": [275, 550, 823, 1111],
	"hotwire": [276, 555, 836, 1112],
	"highscore": [282, 556, 832, 1115],
}
var hero: String

func _initialize() -> void:
	for id in SOLES:
		if OS.get_cmdline_user_args().has("--swarm-only") and id!="swarm": continue
		hero = id
		atlas = load(ROOT + id + ".png")
		frames = SpriteFrames.new()
		frames.remove_animation("default")
		for d in DIR.size():
			direction = d
			view = mini(d, 8-d)
			sign_x = -1.0 if d > 4 else 1.0
			forward = Vector2.DOWN.rotated(-d * PI / 4)
			for pose in ACTIONS:
				action = pose
				running = action.begins_with("run")
				if running:
					_clip(action.replace("run","dash"), 10, 60, false)
					_clip(action, 16, 32, true)
				elif action == "walk":
					_clip(action, 16, 26, true)
				else:
					_clip(action, 48, 20, false)
					if action != "idle":
						_clip(action + "_walk", 32 if action == "crouch" else 16, 44 if action == "crouch" else 22, true)
			action = "attack"
			running = false
			_clip(action, 10, 60, false)
			frames.set_animation_loop("attack_" + DIR[d], false)
			_clip("attack_walk", 16, 22, true)
		var err := ResourceSaver.save(frames, ROOT + id + ".res", ResourceSaver.FLAG_COMPRESS)
		if err != OK:
			quit(err)
			return
		print(id, " clips: ", frames.get_animation_names().size())
	quit()

func _pose() -> void:
	var stride := sin(TAU * phase)
	var launch := sin(PI * phase)
	var row := 0
	if action == "attack" and (not moving or absf(stride) < .6):
		row = 3
	elif moving and absf(stride) > .35:
		row = 1 if stride > 0 else 2
	elif running:
		row = 1
	var top: int = 1 if row == 0 else SOLES[hero][row-1] + 2
	var bottom: int = SOLES[hero][row]
	var middle: int = [160, 435, 700, 970, 1240][view]
	var left := middle - 132
	var right := middle + 132
	if hero == "hotwire" and row == 3:
		left = [20, 295, 570, 837, 1103][view]
		right = [287, 564, 827, 1099, 1382][view]
		middle = [160, 414, 663, 954, 1240][view]
	var scale_y := 1.52 if action != "crouch" else 1.18
	var weight := absf(stride) if moving else 0.0
	var lean := (12.0 if running else 4.0) * weight
	var lift := (18.0 if running else 9.0) * weight
	if running and not moving:
		lean = 54 * launch
		lift = 22 * launch
	if action == "attack" and not moving:
		lean = 28 * launch
		lift = 4 * launch
	# Keep the soles planted through breathing, let shoulders lead a lunge.
	for y in 9:
		var v := y / 8.0
		var torso := 1.0 - smoothstep(.5, 1.0, v)
		for x in 3:
			var uv := Vector2(lerpf(left, right, x * .5), lerpf(top, bottom, v))
			var pos := (uv - Vector2(middle, bottom)) * Vector2(1.52 * sign_x, scale_y)
			if moving:
				pos.x *= 1.0 - (1.0 - weight) * (1.0 - torso) * .35
				pos.x += 6 * stride * torso * forward.y
			elif not running and action != "attack":
				pos.y -= 2.5 * (1.0 - cos(TAU * phase)) * torso
			pos.x += lean * forward.x * torso
			pos.y -= lift
			vertices.append(FEET + pos)
			# Swarm's two straight-on strides have the same lead foot.
			if hero == "swarm" and row == 2 and view in [0,4]:
				uv.x = 2 * middle - uv.x
			uvs.append(uv / atlas.get_size())
			if x and y:
				var i := vertices.size() - 1
				indices.append_array(PackedInt32Array([i-4,i-1,i,i-4,i,i-3]))
	if hero=="swarm" and view<3:
		# The upper half of the mesh moves as one rigid head.
		var flip := -1. if row==2 and view==0 else 1.
		var face_scale := Vector2(1.52*sign_x*flip,scale_y)
		for part in preload("res://scripts/swarm_face.gd").quads(row,view):
			var start := vertices.size()
			for point in part[0]:
				vertices.append(vertices[1]+(point-Vector2(middle,top))*face_scale)
				uvs.append(part[1]/atlas.get_size())
			for index in [0,1,2,0,2,3]:
				indices.append(start+index)
