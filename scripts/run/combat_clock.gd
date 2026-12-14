extends RefCounted
const Metro = preload("res://scripts/metro_ui.gd")
## Names describe existing wave progression and time scaling. No combat modifiers.
const STAGES := [
	[0, 1, "EASY", Color("#63f5cc")],
	[180, 5, "GETTING HARDER", Color("#c0f77b")],
	[360, 10, "HARD", Color("#ffbf56")],
	[720, 20, "BRUTAL", Color("#ff784d")],
	[1200, 30, "IMPOSSIBLE", Color("#ff497f")],
]

static func stage(seconds: int, wave: int) -> int:
	for i in range(STAGES.size()-1, 0, -1):
		if seconds >= STAGES[i][0] or wave >= STAGES[i][1]:
			return i
	return 0

static func draw(c: Control, seconds: int, wave: int) -> void:
	var index := stage(seconds, wave)
	var color: Color = STAGES[index][3]
	var label: String = STAGES[index][2]
	var time := "%02d:%02d" % [seconds/60, seconds%60]
	var font := Metro.font()
	var split := 56.0 + font.get_string_size(time, HORIZONTAL_ALIGNMENT_LEFT,-1,30).x
	var width := split + 40 + font.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,21).x
	var at := Vector2(roundf((c.get_viewport_rect().size.x-width)*.5),17)
	Metro.frame(c,Rect2(at,Vector2(width,52)),8)
	var pivot := at + Vector2(24,26)
	c.draw_circle(pivot, 11, color, false, 2, true)
	c.draw_polyline(PackedVector2Array([pivot+Vector2(0,-7),pivot,pivot+Vector2(5,3)]),color,2,true)
	c.draw_string(font,at+Vector2(42,36),time,HORIZONTAL_ALIGNMENT_LEFT,-1,30,Color.WHITE)
	c.draw_rect(Rect2(at+Vector2(split,12),Vector2(2,28)),Color("#605375"))
	c.draw_string(font,at+Vector2(split+18,33),label,HORIZONTAL_ALIGNMENT_LEFT,-1,21,color)
	var step := width / STAGES.size()
	for i in STAGES.size():
		c.draw_rect(Rect2(at+Vector2(i*step,50), Vector2(step-2,3)),color if i <= index else Color("#534366"))
