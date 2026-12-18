extends RefCounted
## A port is one tile wide, at tile index 3 along either shared edge.
## The digits are always front-left, front-right, back-left, back-right.
const Elevation = preload("res://scripts/map/elevation.gd")
const SIZE := 7
const FULL := Vector2i(SIZE,SIZE)
const CENTER := Vector2(3,3)
const SIDES := ["sw", "se", "nw", "ne"]
const LABELS := ["Front left", "Front right", "Back left", "Back right"]
const THEMES := {
	"alley": ["BACK ALLEY", "Drain", "kit:locker", "Betty", "patch"],
	"street": ["NEON STREET", "Boulevard", "kit:divider", "Streetlamp", "zebra"],
	"yard": ["LOADING YARD", "Freight", "kit:cargo", "FloorLight", "freight"],
	"roof": ["ROOFTOPS", "Airside", "kit:cooler", "Betty", "vents"],
	"concrete": ["CONCRETE WORKS", "Terrace", "kit:wall", "Streetlamp", "brass"],
	"catwalk": ["CATWALK WORKS", "Foundry", "kit:power", "FloorLight", "grille"],
	"rooms": ["GUTTED ROOMS", "Atrium", "kit:plinth", "Betty", "squares"],
	"district": ["AFTER HOURS", "Night Market", "kit:stall", "Streetlamp", "pink"],
	"landmarks": ["LANDMARKS", "Skyline", "kit:booth", "Streetlamp", "blue"],
}
const AXES := [Vector2.DOWN, Vector2.RIGHT, Vector2.LEFT, Vector2.UP]
const TURNS := [2,1,3,0]


static func signature(code: String) -> String:
	var bits := ""
	for digit in code:
		bits += "0" if digit == "0" else "1"
	return bits


static func midpoint(i: int) -> Vector2:
	return CENTER + AXES[i] * (SIZE * .5)


## Read actual geometry after editing. A slope may end on the border but
## cannot run sideways along it, and an edge can only carry one connection.
static func measure(props: Array, issues := PackedStringArray(), base := 0) -> String:
	var levels := ["0","0","0","0"]
	for pr in props:
		var key: String = pr[0]
		if not key.begins_with(Elevation.PREFIX):
			continue
		var tier := int(key.right(1))
		if tier + base > Elevation.MAX_LEVEL:
			issues.append("This piece would exceed level 6.")
			continue
		var group: int = Elevation.PARTS[key.substr(5,key.length()-6)][3]
		var facing: Vector2 = Elevation.AXES[pr[4]]
		var half := Elevation.footprint(key,pr[4]) * .5
		var at := Vector2(pr[1],pr[2])
		for i in 4:
			var dir: Vector2 = AXES[i]
			var delta := at + dir * half - midpoint(i)
			if absf(delta.dot(dir)) > .001:
				continue
			var level := tier
			if group >= 2 and facing == -dir:
				level = 0 if group == 2 else tier - 1
			if level == 0:
				continue
			if delta.length() > .001 or half.dot(dir.orthogonal().abs()) != .5 or (group >= 2 and facing.dot(dir) == 0):
				issues.append("%s needs a one-tile level edge on the mint guide." % LABELS[i])
				continue
			if levels[i] != "0":
				issues.append("%s has overlapping elevated exits." % LABELS[i])
			levels[i] = str(level)
	for i in 4:
		levels[i] = str(base + int(levels[i]))
	return "".join(levels)


static func library() -> Array:
	var cells := []
	var themes := THEMES.keys()
	for theme in themes:
		cells.append(make_cell(theme, "0000"))
	for number in range(1, 625):
		var code := ""
		var value := number
		for i in 4:
			code = str(value % 5) + code
			value /= 5
		cells.append(make_cell(themes[number % themes.size()], code))
	# A street approach, a continuous district or a district with one
	# rising exit. The remaining three sides meet at the floor level.
	for base in range(Elevation.MAX_LEVEL + 1):
		if base > 0:
			for theme in themes:
				cells.append(district(theme,base))
		for target in range(base+1,Elevation.MAX_LEVEL+1):
			for edge in 4:
				for style in 2:
					var theme: String = themes[(base+target+edge+style*4)%themes.size()]
					cells.append(district(theme,base,edge,target))
	return cells


static func district(theme: String, base: int, edge := -1, target := 0) -> Dictionary:
	var cell := make_cell(theme,"0000")
	cell.base_level = base
	cell.props.remove_at(0) # Keep the middle open for the crossing.
	cell.station_slot -= 1
	if edge >= 0:
		var rise := target - base
		cell.access_rise = rise
		var at: Vector2 = midpoint(edge) - AXES[edge] * (rise * .5)
		var kind := "stairs" if THEMES.keys().find(theme) % 2 == 0 else "ramp"
		cell.props.append(["rise:"+kind+str(rise),at.x,at.y,1,TURNS[edge]])
		if edge == 2 and rise >= 4:
			cell.spot = Vector2(2,4)
	cell.levels = measure(cell.props,PackedStringArray(),base)
	cell.signature = signature(cell.levels)
	cell.id = "%s/district%d_%s" % [theme,base,cell.levels]
	cell.name = "%s L%d" % [THEMES[theme][1],base]
	if edge >= 0:
		cell.name += " → L%d" % target
	return cell


static func make_cell(theme: String, code: String) -> Dictionary:
	var spec: Array = THEMES[theme]
	var bits := signature(code)
	var kind: String = ["Court", "Landing", "Bend", "Fork", "Cross"][bits.count("1")]
	if bits in ["1001", "0110"]:
		kind = "Throughway"
	var props := []
	var special := {}
	var openings := {}
	for side in SIDES:
		openings[side + "0"] = [[.125, 3.0]]
		openings[side + "1"] = [[0.0, 3.875]]
	var style := THEMES.keys().find(theme)
	var stairs := style % 2 == 0
	if code != "0000":
		# A full-width landing with a clear approach on the front edge.
		var hub: String = ["market","terrace","yard","hangar"][style % 4]
		# Keep the crossing underneath the overhead landing open in both directions.
		props.append(["rise:" + hub + "2", 3, 2.5, 1, 1, true])
		props.append(["rise:stairs2" if stairs else "rise:ramp2", 4, 4.5, 1, 0])
		for edge in 4:
			_arm(props, edge, int(code[edge]), stairs)
	else:
		props.append(["kit:bench", 3, 3, 1, style % 4])
	# Furniture stays in the corners, clear of all four lanes.
	props.append([spec[3], .8, .8, 0, false])
	var lights := ["Halo","Flood","Twin","Pylon","Arc","Spot"]
	props.append([lights[style % lights.size()], 5.65, 5.5, 0, true, 0])
	if code != "0000":
		props.append([lights[(style+2) % lights.size()], 2.15, 2.15, 0, false, 2])
	var station_slot := props.size()
	props.append([spec[2], 5, 1, 1, style % 4])
	var south: String = ["vent","stop","case","cooler","bench","relay","locker","booth","rail"][style]
	props.append(["kit:" + south, 1, 5.25, 1, 0])
	# Keep the extra cover outside the central approaches and station slot.
	var equipment := ["capacitor","transit","capsule","chill","solar","bass"]
	var variant := (style+int(code))%equipment.size()
	props.append(["kit:"+equipment[variant],5.4,4.25,1,0])
	for p in [Vector2i(1,4), Vector2i(4,4), Vector2i(1,1)]:
		special[p] = spec[4]
	return {"id":theme + "/" + code, "name":"%s %s %s" % [spec[1],kind,code],
		"theme":theme, "theme_title":spec[0], "focus":"centre", "size":FULL,
		"shape":"landmark", "special":special, "props":props, "spot":Vector2(1.5,4),
		"signature":bits, "levels":code, "openings":openings, "station_slot":station_slot}


static func _arm(props: Array, edge: int, target: int, stairs: bool) -> void:
	if target == 0:
		return
	var direction: Vector2 = AXES[edge]
	var turn: int = TURNS[edge]
	var origin := CENTER if edge == 0 else CENTER + direction
	var length := 3 if edge == 0 else 2
	var level := 2
	for i in range(1, length + 1):
		var at := origin + direction * i
		var key := "pad" + str(level)
		var facing := turn
		if level != target:
			var next := level + signi(target - level)
			key = ("flight" if stairs else "link") + str(maxi(next,level))
			if next < level:
				facing = (turn + 2) % 4
			level = next
		# Suspended spans preserve street-level circulation underneath.
		props.append(["rise:" + key, at.x, at.y, 1, facing, true])


## Smaller workshop drafts retain their dimensions on disk. In a run, put
## them in the back corner of a standard plot with a clear service lane.
static func full_size(source: Dictionary) -> Dictionary:
	if source.size == FULL:
		return source
	var cell := source.duplicate(true)
	cell.size = FULL
	cell.shape = "landmark"
	if source.size == Vector2i(6,6):
		return cell
	cell.props.append(["HalfWall", 5, 5, 0, false])
	for side in SIDES:
		var across: int = source.size.x if side in ["sw","ne"] else source.size.y
		var depth: int = source.size.y if side in ["sw","ne"] else source.size.x
		for k in 2:
			if k * 3 >= across or (depth == 3 and side in ["sw","se"]):
				cell.openings[side + str(k)] = [[.125,3.875 if k else 2.875]]
	return cell
