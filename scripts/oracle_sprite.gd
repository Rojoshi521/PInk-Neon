extends "res://scripts/photographer_sprite.gd"
## Panel bounds, belt X, crown, belt Y and sole. West uses mirrored panels.
const PANELS := {
	"idle":[[70,373,234,12,402,706],[468,813,680,12,402,706],[881,1221,1100,12,402,706],[1328,1656,1527,12,395,706],[1783,2101,1924,12,395,706]],
	"camera":[[70,374,233,19,395,704],[468,834,678,19,395,704],[879,1271,1101,19,395,704],[1332,1706,1547,19,387,704],[1779,2087,1917,19,387,704]],
	"rifle":[[89,350,231,36,404,680],[463,880,625,36,404,680],[883,1348,1048,36,404,680],[1353,1745,1516,36,392,680],[1798,2070,1920,36,392,680]],
	"run":[[28,367,214,26,402,710],[432,821,640,31,411,710],[848,1292,1070,30,409,710],[1363,1752,1558,26,392,710],[1820,2167,1995,23,392,710]],
	"crouch":[[53,458,254,61,512,697],[480,889,677,61,512,697],[902,1274,1082,61,504,697],[1330,1713,1523,61,492,697],[1738,2129,1936,61,492,697]]
}
const TIPS := {"rifle":[Vector2(237,268),Vector2(868,260),Vector2(1335,257),Vector2(1728,260),Vector2(1918,257)]}
const LENSES := [Vector2(250,232),Vector2(789,205),Vector2(1242,201),Vector2(1682,203),Vector2(1920,216)]
const AQUA := Color("79fcfa")

func _init():
	art = load("res://art/photographer/oracle.res")
	panels = PANELS
	tips = TIPS
	lenses = LENSES
	alternate = "_vision"
	reference = [166,860,581,7,734,1273]
	cloth = Color("293649")
	flash_color = AQUA

func hem(key: String) -> float:
	if key=="run": return 36.
	return 24. if key=="rifle" else 16.

func leg(socket: Vector2,knee: Vector2,ankle: Vector2,turn: float,dir: float,which: int,shadow: Color):
	var tex := texture("idle")
	c._segment(socket,knee,16.,cloth*shadow)
	c._segment(knee,ankle,13.,Color("232e3c")*shadow)
	c.draw_set_transform(socket,socket.angle_to_point(knee)-PI/2,Vector2(-which,1))
	c.draw_texture_rect_region(tex,Rect2(-14,2,28,25),Rect2(139,456,70,75),shadow)
	var flip := signf(dir) if absf(dir)>.35 else float(which)
	c.draw_set_transform(ankle,turn,Vector2(flip,1))
	c.draw_texture_rect_region(tex,Rect2(-14,-19,39,30),Rect2(1014,595,158,111),shadow)
	c.draw_set_transform(Vector2.ZERO,0.)
