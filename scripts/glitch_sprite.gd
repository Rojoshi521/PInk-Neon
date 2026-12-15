extends "res://scripts/illustrated_rider.gd"

const CYAN := Color("34fff6")
const PINK := Color("ff14cd")
var damage_flash := 0.

func _init():
	art = load("res://art/trio/glitch.res")
	panels = {
		"idle":[[40,405,226,11,354,708],[505,861,690,12,355,706],[920,1220,1090,12,355,706],[1360,1690,1510,15,355,706],[1775,2132,1954,15,355,706]],
		"seal":[[60,415,226,19,370,706],[502,844,687,19,370,706],[910,1249,1080,11,370,706],[1330,1670,1475,16,370,706],[1775,2110,1923,16,370,706]],
		"rifle":[[53,439,217,31,356,691],[490,857,661,30,356,691],[900,1255,1065,29,356,691],[1330,1700,1480,31,356,691],[1770,2136,1923,32,356,691]],
		"run":[[44,398,228,16,372,712],[457,829,662,16,376,712],[904,1250,1084,16,376,712],[1315,1685,1485,16,376,712],[1776,2125,1956,16,376,712]],
		"crouch":[[16,429,233,82,443,648],[450,846,659,82,438,648],[880,1268,1060,82,440,648],[1301,1708,1490,82,438,648],[1768,2155,1950,82,438,648]]
	}
	tips = {"rifle":[Vector2(423,232),Vector2(843,231),Vector2(1238,233),Vector2(1685,235),Vector2(2118,235)]}
	alternate = "_fatal"
	reference = [225,930,583,10,642,1266]
	cloth = Color("302639")
	flash_color = CYAN

func pose() -> String:
	if c.shot>0: return "rifle"
	if c.dash_extension>.2 or c.sprint: return "run"
	if c.cast_time>.025 or c.special>.025: return "seal"
	if c.low>.52 and c.stride<.1: return "crouch"
	if c.stride>.1: return "run"
	return "reference" if view()==1 else "idle"

func hem(key: String) -> float:
	return 60. if key=="run" else 132.

func leg(socket: Vector2,knee: Vector2,ankle: Vector2,turn: float,dir: float,which: int,shadow: Color):
	var pink: bool = which*c.side<0
	c._segment(socket,knee,21.,cloth*shadow)
	c._segment(knee,ankle,17.,Color("21192b")*shadow)
	var flip := signf(dir) if absf(dir)>.35 else float(which)
	c.draw_set_transform(socket.lerp(knee,.55),turn*.3,Vector2(flip,1))
	c.draw_texture_rect_region(texture("idle"),Rect2(-11,-11,22,29),Rect2(131 if pink else 254,443,62,93),shadow)
	c.draw_set_transform(ankle,turn,Vector2(flip,1))
	c.draw_texture_rect_region(texture("idle"),Rect2(-17,-19,44,30),Rect2(1009,595,157,112) if pink else Rect2(666,595,130,112),shadow)
	c.draw_set_transform(Vector2.ZERO,0.)

func _echoes(key: String,center: Vector2):
	var p := panel(key)
	var zoom: float = (112. if key=="crouch" else 130.)/(p[4]-p[3])
	# Align the echoes with the rig's belt and ground line independently.
	var upper := Rect2(p[0],p[3],p[1]-p[0],p[4]-p[3])
	var lower := Rect2(p[0],p[4],upper.size.x,p[5]-p[4])
	var x: float = (p[0]-p[2])*zoom
	var width := upper.size.x*zoom
	var split := maxf(damage_flash,c.dash_extension)
	for i in 2:
		var spread := Vector2((1-2*i)*(6+split*17+sin(time*5)*2),0)
		var trail: Vector2 = -c.travel*c.stride*(i+1)*(15.+split*13.)
		var tint := Color(CYAN if i==0 else PINK,.28+split*.16)
		c.draw_set_transform(center+spread+trail,tilt(),Vector2(c.side,1))
		c.draw_texture_rect_region(texture(key),Rect2(x,-upper.size.y*zoom,width,upper.size.y*zoom),upper,tint)
		c.draw_texture_rect_region(texture(key),Rect2(x,0,width,-center.y),lower,tint)
	c.draw_set_transform(Vector2.ZERO,0.)

func paint():
	var key := pose()
	var center := pivot()
	if key=="crouch": center.y = -42.
	if c.costume!=null and (damage_flash>.1 or c.dash_extension>.1):
		_echoes(key,center)
	super.paint()
	if c.costume==null: return
	if key=="rifle":
		var t: float = 1.-c.shot/c.shot_length
		var tip := mount(true)
		for i in 7:
			var pixel: Vector2 = tip+c.look.rotated((i-3)*.19)*(7.+t*(29.+i*4.))
			c.draw_rect(Rect2(pixel-Vector2.ONE*4,Vector2.ONE*8),Color(PINK if i%2 else CYAN,1.-t))
