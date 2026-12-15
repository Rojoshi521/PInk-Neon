extends "res://scripts/illustrated_rider.gd"
## Hand-registered illustration panels. Source units are pixels, stage units
## are half-sheet pixels, just like the rider's other eight-way animations.
const ART = preload("res://art/protagonist/deadeye.res")
const GOLD := Color("ffbc28")
const DENIM := Color("424d6c")
# x bounds, belt center x, top of hat, belt line, bottom of boot.
const PANELS := {
	"idle":[[10,378,196,57,526,817],[382,750,583,57,526,817],[757,1066,905,57,526,817],[1068,1410,1232,57,526,817],[1412,1770,1586,57,526,817]],
	"pistol":[[76,346,210,73,414,640],[480,806,632,75,414,640],[914,1277,1040,73,414,640],[1352,1710,1488,75,414,640],[1825,2101,1962,73,414,640]],
	"rifle":[[54,316,186,77,411,638],[443,840,582,88,411,638],[903,1355,1034,94,411,638],[1414,1782,1540,91,411,638],[1865,2118,1993,87,411,638]],
	"run":[[14,418,222,42,441,695],[449,855,640,45,441,695],[856,1288,1053,46,441,695],[1310,1721,1481,48,428,695],[1765,2148,1956,49,426,695]],
	"crouch":[[19,428,224,130,525,683],[465,873,627,121,525,683],[890,1268,1030,122,525,683],[1300,1690,1440,126,525,683],[1722,2155,1936,123,525,683]]
}
const TIPS := {
	"pistol":[Vector2(163,295),Vector2(793,276),Vector2(1266,274),Vector2(1699,276),Vector2(1962,269)],
	"rifle":[Vector2(187,297),Vector2(816,287),Vector2(1340,294),Vector2(1762,292),Vector2(1993,263)]
}

func _init():
	art = ART
	panels = PANELS
	tips = TIPS
	alternate = "_gold"
	reference = [222,900,584,6,800,1275]
	cloth = DENIM
	flash_color = GOLD

func boot(at: Vector2, turn: float, dir: float, which: int, shadow: Color):
	var flip := signf(dir) if absf(dir)>.35 else float(which)
	c.draw_set_transform(at,turn,Vector2(flip,1))
	# Separate heel and spur from the profile illustration.
	c.draw_texture_rect_region(texture("idle"),Rect2(-24,-26,48,37),Rect2(808,674,190,146),shadow)
	c.draw_set_transform(Vector2.ZERO,0.)
