extends "res://scripts/illustrated_rider.gd"
## x bounds, belt center, hairline top, waist and floor in source pixels.
const PANELS := {
	"idle":[[80,428,250,31,456,681],[501,850,670,32,456,681],[917,1219,1080,32,456,681],[1331,1634,1484,32,456,681],[1733,2090,1912,32,456,681]],
	"pistol":[[101,385,233,62,440,663],[497,831,636,62,440,663],[920,1275,1040,62,440,663],[1332,1705,1473,62,440,663],[1752,2150,1880,62,440,663]],
	"rifle":[[42,340,192,50,443,671],[457,843,585,50,443,671],[873,1330,1004,50,443,671],[1365,1762,1486,50,443,671],[1810,2091,1945,50,443,671]],
	"run":[[71,402,231,72,431,674],[452,827,604,69,432,674],[833,1248,1033,68,428,674],[1290,1713,1475,69,430,674],[1771,2107,1943,61,420,674]],
	"crouch":[[62,415,235,182,535,686],[494,833,627,182,535,686],[924,1222,1014,182,535,686],[1332,1667,1441,182,535,686],[1744,2112,1938,182,535,686]]
}
const LEFT := {
	"idle":[[103,280,189,11,224,341],[407,570,479,11,224,341],[698,880,792,11,224,341]],
	"pistol":[[43,278,188,352,551,661],[341,566,478,352,551,661],[651,889,797,352,551,661]],
	"rifle":[[47,271,182,675,875,992],[317,569,484,675,875,992],[639,895,796,675,875,992]],
	"run":[[47,289,172,1007,1180,1309],[353,605,482,1007,1180,1309],[670,922,800,1007,1180,1309]],
	"crouch":[[73,275,187,1326,1514,1599],[383,564,504,1326,1514,1599],[687,894,800,1326,1514,1599]]
}
const MUZZLES := {
	"pistol":[Vector2(193,274),Vector2(803,259),Vector2(1258,257),Vector2(1688,259),Vector2(2134,259)],
	"rifle":[Vector2(258,290),Vector2(824,283),Vector2(1316,280),Vector2(1744,281),Vector2(1945,275)]
}
const LEFT_TIPS := {
	"pistol":[Vector2(63,457),Vector2(357,457),Vector2(668,457)],
	"rifle":[Vector2(61,804),Vector2(330,800),Vector2(653,800)]
}

func _init():
	art = load("res://art/protagonist/bulletstorm.res")
	panels = PANELS
	tips = MUZZLES
	alternate = "_war"
	reference = [228,921,579,56,891,1276]
	cloth = Color("332f34")
	flash_color = Color("ff712f")

func left_view() -> bool:
	return c.side<0 and view() in [1,2,3]

func pose() -> String:
	var key := super.pose()
	if key=="reference" and left_view(): return "idle"
	# The straight rear pistol drawing is angled right. Use the unobstructed
	# back silhouette when aiming directly away.
	if key=="pistol" and view()==4: return "rifle"
	return key

func texture(key: String) -> Texture2D:
	return super.texture("left" if left_view() else key)

func panel(key: String) -> Array:
	if not left_view(): return super.panel(key)
	var p: Array = LEFT[key][view()-1]
	return [971-p[1],971-p[0],971-p[2],p[3],p[4],p[5]]

func mount(muzzle: bool) -> Vector2:
	if view()==4: return pivot()+Vector2.UP*57
	if not left_view() or c.weapon not in LEFT_TIPS: return super.mount(muzzle)
	var i := view()-1
	var p: Array = LEFT[c.weapon][i]
	var tip: Vector2 = LEFT_TIPS[c.weapon][i]-Vector2(p[2],p[4])
	if not muzzle: tip = Vector2(tip.x*.47,tip.y+20.)
	return pivot()+(tip*(130./(p[4]-p[3]))).rotated(tilt())

func hem(key: String) -> float:
	if key!="run": return 9. if left_view() else 16.
	return 3. if left_view() else 9.

func leg(socket: Vector2,knee: Vector2,ankle: Vector2,turn: float,dir: float,which: int,shadow: Color):
	var cyborg := which==(1 if c.look.y>=0 else -1)
	var tex := super.texture("idle")
	c._segment(socket,knee,16.,cloth*shadow)
	var thigh := socket.distance_to(knee)
	c.draw_set_transform(socket,socket.angle_to_point(knee)-PI/2)
	c.draw_texture_rect_region(tex,Rect2(-14,0,28,thigh),Rect2(176,459,74,74),shadow)
	c.draw_set_transform(Vector2.ZERO,0.)
	c._segment(knee,ankle,12.,Color("565058" if cyborg else "2c282f")*shadow)
	var shin := knee.distance_to(ankle)
	c.draw_set_transform(knee,knee.angle_to_point(ankle)-PI/2)
	var strip := Rect2(269,531,72,94) if cyborg else Rect2(160,550,77,71)
	c.draw_texture_rect_region(tex,Rect2(-11,0,22,shin),strip,shadow)
	c.draw_set_transform(Vector2.ZERO,0.)
	boot(ankle,turn,dir,which,shadow)
	var cap := Rect2(276,498,67,65) if cyborg else Rect2(166,513,75,68)
	c.draw_texture_rect_region(tex,Rect2(knee-Vector2(12,12),Vector2(24,24)),cap,shadow)

func boot(at: Vector2, turn: float, dir: float, which: int, shadow: Color):
	var flip := signf(dir) if absf(dir)>.35 else float(which)
	var cyborg := which==(1 if c.look.y>=0 else -1)
	c.draw_set_transform(at,turn,Vector2(flip,1))
	var src := Rect2(256,604,123,80) if cyborg else Rect2(140,602,113,82)
	c.draw_texture_rect_region(super.texture("idle"),Rect2(-14,-12,34,23),src,shadow)
	c.draw_set_transform(Vector2.ZERO,0.)
