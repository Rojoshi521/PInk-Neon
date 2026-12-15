extends RefCounted
## Common registration, action selection and foot planting for illustrated Prestiges.
var panels: Dictionary
var tips: Dictionary
var art: SpriteFrames
var alternate: String
var reference: Array
var cloth: Color
var flash_color: Color

func panel(key: String) -> Array:
	return reference if key=="reference" else panels[key][view()]

var c: Node2D
var ascended := false
var time := 0.

func texture(key: String) -> Texture2D:
	# Both ranks wear the Transcendent palette. Rank still tracks the live build.
	return art.get_frame_texture(key+alternate,0)

func leg(socket: Vector2,knee: Vector2,ankle: Vector2,turn: float,dir: float,which: int,shadow: Color):
	c._segment(knee,ankle,14.,Color("303853")*shadow)
	c._segment(socket,knee,17.,cloth*shadow)
	boot(ankle,turn,dir,which,shadow)

func boot(_at: Vector2, _turn: float, _dir: float, _which: int, _shadow: Color):
	pass

func hem(key: String) -> float:
	return 27. if key=="run" else 29.

func view() -> int:
	return clampi(roundi(absf(c.look.angle_to(Vector2.DOWN))*4./PI),0,4)

func pose() -> String:
	if c.shot>0 and c.weapon!="": return c.weapon
	if c.low>.52 and c.stride<.1: return "crouch"
	if c.dash_extension>.25 or c.sprint: return "run"
	if c.weapon!="" and c.draw_weight>.4: return c.weapon
	if c.stride>.1 or c.cast_time>0: return "run"
	if view()==1: return "reference"
	return "idle"

func pivot() -> Vector2:
	return c.hip+c.reach*.36+Vector2.UP*10.*(1.-c.stride)*(1.-c.dash_extension)

func tilt() -> float:
	return c.pitch-c.side*(.075*c.kick+.22*sin(PI*maxf(0.,c.reload_phase)))

func mount(muzzle: bool) -> Vector2:
	if c.weapon not in tips: return c.hip
	var i := view()
	var p := panel(c.weapon)
	var tip: Vector2 = tips[c.weapon][i]-Vector2(p[2],p[4])
	if not muzzle: tip = Vector2(tip.x*.47,tip.y+40.)
	tip *= Vector2(c.side,1.)*(130./(p[4]-p[3]))
	return pivot()+tip.rotated(tilt())

func paint():
	var key := pose()
	var p := panel(key)
	var tex := texture(key)
	var squat := key=="crouch"
	var standing: bool = c.stride<.1 and c.dash_extension<.02 and c.skid<=0 and key!="run"
	var top: float = p[3]-5
	var width: float = p[1]-p[0]
	var zoom: float = (112. if squat else 130.)/(p[4]-p[3])
	var offset := Vector2(p[0]-p[2],top-p[4])
	var belt := pivot()
	var spin := tilt()
	var breath := sin(time*3.2)*1.2
	if not standing:
		c._stride()
		var cut: float = p[4]+hem(key)
		c.draw_set_transform(belt,spin,Vector2(c.side,1.)*zoom)
		c.draw_texture_rect_region(tex,Rect2(offset,Vector2(width,cut-top)),Rect2(p[0],top,width,cut-top))
	else:
		# Pin soles to the floor through recoil, breathing and weapon changes.
		# Three bands keep the entire illustrated face rigid.
		var bottom: float = p[5]+2
		if squat: belt.y = -42.
		belt.y += breath
		var uv := PackedVector2Array()
		var points := PackedVector2Array()
		for y in [top,p[4],p[4]+(50 if squat else 95),bottom]:
			var progress := smoothstep(p[4],bottom,y)
			var center := belt.lerp(Vector2(0,-(bottom-p[4])*zoom),progress)
			for x in [p[0],p[1]]:
				var local := Vector2((x-p[2])*c.side,y-p[4])*zoom
				points.append(center+local.rotated(spin*(1.-progress)))
				uv.append(Vector2(x,y)/tex.get_size())
		for j in [0,2,4]:
			var verts := PackedVector2Array()
			var coords := PackedVector2Array()
			for i in [j,j+1,j+3,j+2]:
				verts.append(points[i])
				coords.append(uv[i])
			c.draw_polygon(verts,PackedColorArray([Color.WHITE]),coords,tex)
	c.draw_set_transform(Vector2.ZERO,0.)
