extends "res://scripts/illustrated_rider.gd"

const PANELS := {
	"idle":[[47,382,210,10,384,710],[483,830,666,14,384,710],[911,1230,1085,16,384,708],[1358,1684,1520,14,375,709],[1780,2118,1948,12,375,708]],
	"seal":[[57,426,220,19,380,705],[493,866,665,20,380,705],[914,1262,1080,16,380,704],[1339,1678,1500,15,380,704],[1779,2139,1930,17,380,704]],
	"rifle":[[43,425,196,18,355,691],[465,860,657,19,355,692],[880,1265,1054,18,355,691],[1300,1682,1490,19,350,691],[1742,2150,1916,15,350,691]],
	"run":[[39,382,222,22,375,698],[450,831,668,21,378,697],[842,1256,1080,22,375,697],[1340,1705,1510,22,370,697],[1792,2132,1960,22,370,697]],
	"crouch":[[45,417,231,70,484,664],[452,851,665,69,480,664],[868,1269,1090,63,480,664],[1312,1693,1500,68,480,663],[1757,2129,1944,70,480,654]]
}

func _init():
	art = load("res://art/trio/jackpot.res")
	panels = PANELS
	tips = {"rifle":[Vector2(410,231),Vector2(845,231),Vector2(1250,231),Vector2(1666,231),Vector2(2135,231)]}
	alternate = "_fortune"
	reference = [260,899,584,5,655,1266]
	cloth = Color("352233")
	flash_color = Color("ffd12b")

func pose() -> String:
	if c.shot>0: return "rifle"
	if c.dash_extension>.2 or c.sprint: return "run"
	if c.cast_time>.025 or c.special>.025: return "seal"
	if c.low>.52 and c.stride<.1: return "crouch"
	if c.stride>.1: return "run"
	return "reference" if view()==1 else "idle"

func hem(key: String) -> float:
	if key=="run": return 84. if view() in [1,2,3] else 36.
	return 99.

func leg(socket: Vector2,knee: Vector2,ankle: Vector2,turn: float,dir: float,which: int,shadow: Color):
	c._segment(socket,knee,20.,cloth*shadow)
	c._segment(knee,ankle,16.,Color("2a192b")*shadow)
	var stripe := Color("ffe592")
	c.draw_polyline(PackedVector2Array([socket,knee,ankle]),stripe*shadow,4.,true)
	var flip := signf(dir) if absf(dir)>.35 else float(which)
	c.draw_set_transform(ankle,turn,Vector2(flip,1))
	c.draw_texture_rect_region(texture("idle"),Rect2(-17,-19,44,30),Rect2(1001,605,166,106),shadow)
	c.draw_set_transform(Vector2.ZERO,0.)

func paint():
	super.paint()
	if c.costume==null: return
	var key := pose()
	if key=="rifle":
		var t: float = 1.-c.shot/c.shot_length
		var at: Vector2 = mount(true)+c.look*(12.+t*48.)
		c.draw_texture_rect(texture("coin1"),Rect2(at-Vector2.ONE*12.,Vector2.ONE*24.),false,Color(Color.WHITE,1.-t*t))
