extends AnimatedSprite2D
## The Regent of District 00. Pixel parts are drawn once, then posed on the boss clock.
const PALETTE := [Color("060610"),Color("19182b"),Color("353347"),Color("67647a"),Color("aca9bf"),Color("e6e4f5"),Color.WHITE]
static var plates := {}
var sheet: Image
var parts := {}
var time := 0.
var outgoing := {}
var settle := 0.
var stance := "arrival"
var progress := 0.
var split := false
var look := 0.
var burst := 0.
var core_angle := 0.

func _rect(x:int,y:int,w:int,h:int,c:int):
	sheet.fill_rect(Rect2i(x,y,w,h),PALETTE[c])

func _poly(points: Array, c: int):
	var poly := PackedVector2Array()
	for i in range(0,points.size(),2):
		poly.append(Vector2(points[i],points[i+1]))
	for y in sheet.get_height():
		var xs := []
		for i in poly.size():
			var a := poly[i-1]
			var b := poly[i]
			if (a.y<=y)!=(b.y<=y):
				xs.append(roundi(a.x+(y-a.y)*(b.x-a.x)/(b.y-a.y)))
		xs.sort()
		for i in range(0,xs.size(),2):
			_rect(xs[i],y,xs[i+1]-xs[i]+1,1,c)

func _save(id: String):
	plates[id] = ImageTexture.create_from_image(sheet)

func _paint():
	sheet = Image.create(54,80,false,Image.FORMAT_RGBA8)
	# Porcelain shoulder, lapel and a robe tapering into hanging data strips.
	_poly([2,4,26,10,49,1,53,20,38,24,30,43,42,77,20,67,9,79,13,45,3,27],0)
	_poly([5,8,26,14,46,5,47,16,30,28,19,57,12,69,16,43,8,29],2)
	_poly([7,12,20,22,27,26,18,48,18,38,11,32],1)
	_poly([4,5,26,13,48,3,51,17,35,19,20,32,13,24],4)
	_poly([4,5,26,12,48,3,43,10,25,18],6)
	_poly([26,18,44,11,37,16,22,24],1)
	_poly([12,15,21,19,14,20,9,14],5)
	_poly([9,27,14,30,18,48,12,41],4)
	_poly([20,40,32,26,28,41,37,70,24,62],1)
	_poly([27,47,35,65,30,62],3)
	for i in 4:
		_rect(14+i*3,47+i*3,1,15-i*2,5 if i==0 else 3)
		_rect(14+i*3,64+i*3,1,2,6)
	_rect(7,8,3,4,0)
	_rect(8,8,1,2,6)
	_save("mantle")
	sheet = Image.create(46,55,false,Image.FORMAT_RGBA8)
	_poly([2,14,13,20,23,10,33,20,43,14,40,36,31,46,23,54,15,46,6,36],0)
	for i in 5:
		var x: int = [6,14,21,28,36][i]
		var y: int = [11,6,1,6,11][i]
		_rect(x-2,y,7,24-y,0)
		_rect(x,y+1,4,21-y,4)
		_rect(x,y+1,2,21-y,6)
		_rect(x+1,y+4,1,5,1)
	_poly([4,16,23,24,42,16,39,31,23,51,7,31],4)
	_poly([4,16,23,24,23,50,8,31],5)
	_poly([5,18,23,25,41,18,36,29,23,38,10,29],0)
	_poly([11,26,23,27,35,26,23,34],6)
	_poly([15,35,21,40,21,46],2)
	_poly([31,35,25,40,25,46],1)
	_rect(22,39,2,9,0)
	_save("mask")
	sheet = Image.create(23,62,false,Image.FORMAT_RGBA8)
	_poly([0,0,22,9,21,46,16,44,15,58,12,55,11,61,6,57,6,38,1,32],0)
	_poly([2,4,19,11,18,42,13,38,10,54,8,34,4,30],2)
	_poly([2,4,19,11,16,15,3,8],5)
	_rect(5,12,2,16,4)
	_rect(10,16,5,12,1)
	for j in 5: _rect(11,17+j*2,3,1,5 if j%3==0 else 3)
	_rect(17,19,1,19,6)
	_save("spire")
	for pose in ["palm","fist","point"]:
		sheet = Image.create(31,40,false,Image.FORMAT_RGBA8)
		_poly([3,16,26,12,30,23,22,36,14,39,4,31],0)
		_poly([5,18,25,15,27,23,20,34,13,35,6,29],4)
		_poly([7,21,23,16,21,29,14,33,8,28],1)
		_poly([11,24,16,20,20,24,16,29],6)
		for i in 4:
			var y: int = [7,2,0,5][i] if pose=="palm" or (pose=="point" and i==2) else 12
			var x := 2+i*6
			_rect(x,y,6,21-y,0)
			_rect(x+1,y+1,4,18-y,4)
			_rect(x+1,y+1,2,16-y,6)
			_rect(x+1,y+5,4,1,1)
		_poly([20,23,28,14,30,17,29,25,21,32,18,30],0)
		_poly([21,24,28,17,27,24,21,29],5)
		_save(pose)
	sheet = Image.create(31,31,false,Image.FORMAT_RGBA8)
	for i in [15,13,10,8,4]:
		_poly([15,15-i,15+i,15,15,15+i,15-i,15],{15:0,13:6,10:3,8:0,4:6}[i])
	_save("core")

func _ready():
	if plates.is_empty(): _paint()
	scale = Vector2.ONE*2.5
	for key in ["spire","mantle","palm","mask","core"]:
		var count := 6 if key=="spire" else (4 if key=="palm" else (2 if key=="mantle" else 1))
		for i in count:
			var part := Sprite2D.new()
			part.name = key+str(i)
			part.texture = plates[key]
			part.use_parent_material = true
			part.flip_h = i%2==1
			add_child(part)
			parts[part.name] = part
	pose("arrival",0.,false,0.,0.)

func pose(action: String, ratio: float, phase_two: bool, direction: float, delta: float):
	time += delta
	if stance!=action:
		outgoing.clear()
		settle = 0. if action=="defeat" else .16
		for piece in parts.values():
			outgoing[piece] = piece.transform
	settle = maxf(0.,settle-delta)
	stance = action
	progress = clampf(ratio,0.,1.)
	split = phase_two
	look = lerpf(look,clampf(direction,-1.,1.),1.-exp(-8.*delta))
	burst = maxf(0.,burst-delta*4.)
	var hover := 3.*sin(time*2.7)
	var opening := 1.-smoothstep(0.,.88,progress) if action=="arrival" else 0.
	var collapse := progress if action=="defeat" else 0.
	var expose := sin(progress*PI) if action=="rebuild" else 0.
	var charge := sin(progress*PI) if action in ["columns","zoning","erase","fold"] else 0.
	var bow := 12. if action=="stunned" else 0.
	var lift := hover+12.*opening+bow+7.*burst
	var spread := 1. if split else 0.
	for i in 6:
		var s := -1 if i%2==0 else 1
		var n := floori(i/2.)
		var wing = parts["spire"+str(i)]
		wing.position = Vector2(s*(30+n*10+expose*14+spread*5+charge*3),-76+n*12-lift*.45+sin(time*3+n)*3+opening*60)
		wing.rotation = -s*(.28+n*.25+spread*.3+charge*.3)
	for i in 2:
		var s := i*2-1
		var coat = parts["mantle"+str(i)]
		coat.position = Vector2(s*(15+expose*12+spread*2),-51+lift)
		coat.rotation = s*(.04*sin(time*2)+expose*.18)
	parts.mask0.position = Vector2(look*4,-102+lift-expose*7)
	parts.mask0.rotation = look*.09
	parts.core0.position = Vector2(0,-60+lift)
	# Integrate spin so a new phase cannot retroactively rotate the whole core.
	core_angle = fposmod(core_angle+delta*(1.2+spread*1.8+expose*6.),TAU)
	parts.core0.rotation = core_angle
	parts.core0.scale = Vector2.ONE*(.9+.1*sin(time*5)+expose*.55+burst*.35)
	for i in 4:
		var s := i%2*2-1
		var hand = parts["palm"+str(i)]
		var end := Vector2(60+sin(time*3+i)*3,-82+40*floori(i/2.)+cos(time*3+i)*4)
		var palm := "palm"
		match action:
			"columns":
				end.y += -charge*26+burst*39
				palm = "fist"
			"zoning":
				end.x += charge*19
				end.y -= charge*19
				palm = "point"
			"erase":
				end += Vector2(-22,-34)*charge
			"fold":
				end.y += sin(progress*TAU+i)*24
				palm = "point"
			"rebuild":
				end = end.lerp(Vector2(28,-88+51*floori(i/2.)),expose)
			"stunned":
				end.y += 24
				palm = "fist"
		hand.texture = plates[palm]
		hand.position = Vector2(s*end.x,end.y).lerp(Vector2(0,-60),opening)
		hand.rotation = s*(.45 if i<2 else 1.94)+s*burst*.63
	for part in parts.values():
		if settle>0.:
			var t := 1.-settle/.16
			var progress_part := preload("res://scripts/pose_blend.gd").ease_pose(t if part.name.begins_with("palm") else t/.8)
			part.transform = outgoing[part].interpolate_with(part.transform,progress_part)
		if collapse>0:
			part.position += (part.position-Vector2(0,-62))*collapse*2.+Vector2.DOWN*collapse*collapse*80.
			part.rotation += signf(part.position.x)*collapse*2.
	modulate.a = (1.-opening)*(1.-collapse)
	queue_redraw()

func _draw():
	var center := Vector2(0,-76)
	draw_arc(center,51,0,TAU,64,Color("080713"),4)
	draw_arc(center,51,0,TAU,64,Color.WHITE,1.4)
	for i in 24:
		var v := Vector2.RIGHT.rotated(time*.38+i*TAU/24.)
		draw_line(center+v*49,center+v*(57 if i%3==0 else 53),Color.WHITE,1.4)
	if split or stance=="rebuild":
		for i in 4:
			var angle := time*1.5+i*PI*.5
			draw_arc(center,63,angle,angle+1.08,16,Color.WHITE,2)
	for i in 4:
		var end: Vector2 = parts["palm"+str(i)].position
		var p := Vector2(0,-70)
		for j in 10:
			var w := (j+1.)/10.
			var next := Vector2(0,-70).lerp(end,w)+Vector2.DOWN*sin(w*PI)*17
			draw_line(p,next,Color("060611"),4)
			draw_line(p,next,Color("deddeb"),1)
			p = next

