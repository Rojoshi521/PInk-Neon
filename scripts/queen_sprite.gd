extends "res://scripts/illustrated_rider.gd"
## Swarm uses the rifle slot for the open-palm stinger launch.
const PANELS := {
	"idle":[[57,409,235,11,390,711],[513,835,678,11,390,711],[920,1230,1085,14,390,711],[1338,1647,1500,13,390,711],[1765,2104,1935,6,390,711]],
	"rifle":[[12,388,223,10,396,713],[449,833,621,11,396,713],[865,1246,1011,12,396,713],[1274,1685,1430,14,396,713],[1703,2150,1880,9,396,713]],
	"seal":[[78,418,246,16,390,709],[474,892,700,12,390,709],[902,1256,1080,13,390,709],[1324,1672,1490,13,390,709],[1767,2142,1945,16,390,709]],
	"run":[[6,415,214,12,419,714],[422,860,630,12,414,714],[861,1321,1084,12,402,714],[1323,1748,1500,12,392,698],[1773,2166,1962,12,390,714]],
	"crouch":[[14,434,228,12,494,714],[465,861,663,12,494,714],[869,1307,1076,12,494,714],[1312,1723,1500,15,494,714],[1746,2164,1940,12,494,714]]
}

func _init():
	art = load("res://art/trio/queen.res")
	panels = PANELS
	tips = {"rifle":[Vector2(95,282),Vector2(756,283),Vector2(1166,268),Vector2(1608,265),Vector2(2068,271)]}
	alternate = "_imperial"
	reference = [51,1028,605,5,680,1271]
	cloth = Color("29232d")
	flash_color = Color("46faff")

func pose() -> String:
	if c.shot>0: return "rifle"
	if c.dash_extension>.2 or c.sprint: return "run"
	if c.cast_time>.025 or c.special>.025: return "seal"
	if c.low>.52 and c.stride<.1: return "crouch"
	if c.stride>.1: return "run"
	# The portrait has wings painted into it. Use the directional sheet instead.
	return "idle"

func hem(key: String) -> float:
	return 44. if key=="run" else 71.

func leg(socket: Vector2,knee: Vector2,ankle: Vector2,turn: float,dir: float,which: int,shadow: Color):
	var tex := texture("idle")
	c._segment(socket,knee,18.,cloth*shadow)
	c._segment(knee,ankle,14.,Color("211b27")*shadow)
	c.draw_set_transform(socket,socket.angle_to_point(knee)-PI/2,Vector2(-which,1))
	c.draw_texture_rect_region(tex,Rect2(-13,4,24,26),Rect2(112,474,75,85),shadow)
	var flip := signf(dir) if absf(dir)>.35 else float(which)
	c.draw_set_transform(ankle,turn,Vector2(flip,1))
	c.draw_texture_rect_region(tex,Rect2(-15,-16,42,27),Rect2(995,605,176,106),shadow)
	c.draw_set_transform(Vector2.ZERO,0.)

func draw_bee(canvas: Node2D,pos: Vector2,size: float,dir: float,phase: float):
	var tex := texture("bee")
	canvas.draw_set_transform(pos,.09*sin(phase),Vector2(-1 if dir<0 else 1,1)*size/181.)
	var flap := 13.*(1.+sin(phase))
	canvas.draw_texture_rect_region(tex,Rect2(-90,-105+flap,181,59-flap),Rect2(0,0,181,59))
	canvas.draw_texture_rect_region(tex,Rect2(-90,-46,181,127),Rect2(0,59,181,127))
	canvas.draw_set_transform(Vector2.ZERO,0.)
