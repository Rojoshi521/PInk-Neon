extends "res://scripts/illustrated_rider.gd"
## Swarm uses the rifle slot for the open-palm stinger launch.
const PANELS := {
	"idle":[[16,451,234,53,383,676],[482,881,678,50,383,677],[974,1199,1084,48,383,676],[1327,1673,1490,49,383,675],[1723,2153,1938,48,383,675]],
	"seal":[[46,413,230,40,377,673],[484,841,664,40,377,673],[951,1215,1070,40,377,674],[1346,1669,1500,40,377,673],[1775,2117,1948,40,377,674]],
	"rifle":[[40,409,232,70,377,649],[487,862,657,69,377,650],[957,1250,1056,69,377,648],[1341,1689,1475,69,377,650],[1760,2143,1925,68,377,649]],
	"run":[[18,415,225,70,375,667],[462,855,644,68,370,666],[890,1258,1060,70,363,665],[1321,1718,1500,69,350,666],[1765,2153,1964,71,348,667]],
	"crouch":[[14,423,226,132,440,622],[446,848,640,132,438,623],[873,1262,1050,133,430,624],[1301,1680,1470,133,425,624],[1754,2158,1947,133,425,619]]
}

func _init():
	art = load("res://art/trio/warden.res")
	panels = PANELS
	tips = {"rifle":[Vector2(110,268),Vector2(810,263),Vector2(1226,261),Vector2(1655,250),Vector2(2102,248)]}
	alternate = "_prime"
	reference = [180,1024,606,77,690,1270]
	cloth = Color("24213e")
	flash_color = Color("23faff")

func pose() -> String:
	if c.shot>0: return "rifle"
	if c.dash_extension>.2 or c.sprint: return "run"
	if c.cast_time>.025 or c.special>.025: return "seal"
	if c.low>.52 and c.stride<.1: return "crouch"
	if c.stride>.1: return "run"
	return "reference" if view()==1 else "idle"

func hem(key: String) -> float:
	return 28. if key=="run" else 76.

func leg(socket: Vector2,knee: Vector2,ankle: Vector2,turn: float,dir: float,which: int,shadow: Color):
	var tex := texture("idle")
	c._segment(socket,knee,20.,cloth*shadow)
	c._segment(knee,ankle,16.,Color("19172c")*shadow)
	c.draw_set_transform(knee,turn*.4,Vector2(-which,1))
	c.draw_texture_rect_region(tex,Rect2(-16,-14,32,31),Rect2(124,470,78,82),shadow)
	var flip := signf(dir) if absf(dir)>.35 else float(which)
	c.draw_set_transform(ankle,turn,Vector2(flip,1))
	c.draw_texture_rect_region(tex,Rect2(-18,-19,48,30),Rect2(988,565,205,113),shadow)
	c.draw_set_transform(Vector2.ZERO,0.)

func paint():
	var center := pivot()
	var key := pose()
	if key=="crouch": center.y = -42.
	if key=="seal" and c.costume!=null:
		var core := center+Vector2(0,-33)
		var tint := Color("55ffb7")
		var radius := 70.+sin(time*9.)*5.
		c.draw_arc(core,radius,0,TAU,6,Color(tint,.75),3.,true)
		c.draw_arc(core,radius-5.,0,TAU,6,Color(tint,.35),1.5,true)
	super.paint()
