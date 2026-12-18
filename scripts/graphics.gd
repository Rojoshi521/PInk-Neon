extends RefCounted
## Presentation only. No quality option controls damage, timing or collision.
const LABELS := ["LOW", "MEDIUM", "HIGH"]
const TITLES := {"effects":"COMBAT EFFECTS","ambient":"STREET ANIMATION","particles":"PARTICLES","lighting":"LIGHTING"}
static var effects := 2
static var ambient := 2
static var particles := 2
static var lighting := 2


static func level(key: String) -> int:
	match key:
		"effects": return effects
		"ambient": return ambient
		"particles": return particles
		"lighting": return lighting
	return 2


static func set_level(key: String, value: int):
	value = clampi(value,0,2)
	match key:
		"effects": effects = value
		"ambient": ambient = value
		"particles": particles = value
		"lighting": lighting = value
