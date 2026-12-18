extends Node2D
## A short ribbon in world coordinates plus brief pose echoes. No persistent particles.
const RADIUS := 178.
const Flow = preload("res://scripts/neon_flow.gd")
var ribbon := PackedVector2Array()
var waves := []
var cuts := []
var grade := 0
var clock := 0.
var skid_time := 0.
var ghost_left := 0.
var sampling := 0.
var bright := false
var echo_ink := CanvasItemMaterial.new()


func _ready():
	var ink := CanvasItemMaterial.new()
	ink.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	material = ink
	echo_ink.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	echo_ink.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD


func wave(at: Vector2):
	waves.append([at,0.])


func strike(at: Vector2, heading: Vector2):
	cuts.append([at,0.,heading.angle()])


func skid():
	skid_time = .42


func follow(p,dt: float):
	if bright!=(p.flow.drive>0.):
		bright = p.flow.drive>0.
		p.hit_material.set_shader_parameter("flow",bright)
	if p.flow.rank==0 and grade==0 and skid_time<=0. and waves.is_empty() and cuts.is_empty() and ribbon.is_empty(): return
	grade = p.flow.rank
	clock += dt
	skid_time = maxf(0.,skid_time-dt)
	ghost_left -= dt
	sampling -= dt
	for items in [waves,cuts]:
		for i in range(items.size()-1,-1,-1):
			items[i][1] += dt
			if items[i][1]>.32: items.remove_at(i)
	var feet: Vector2 = p.sprite.global_position
	if sampling<=0.:
		sampling = .022
		if ribbon.size()>0 and feet.distance_to(ribbon[0])>180.: ribbon.clear()
		if grade>0 or skid_time>0.:
			ribbon.insert(0,feet)
		if ribbon.size()>8 or (grade==0 and skid_time<=0. and ribbon.size()>0):
			ribbon.remove_at(ribbon.size()-1)
	# Use the rider's actual rig and facing. The existing dash has its own ghosts.
	if grade>=3 and ghost_left<=0. and p.dash_timer<=0. and ribbon.size()>2 and feet.distance_to(ribbon[2])>9.:
		ghost_left = .085 if grade>=5 else .135
		var echo: Node2D
		if p.motion.visible:
			echo = p.motion.dash_ghost()
		else:
			var still := Sprite2D.new()
			still.texture = p.sprite.sprite_frames.get_frame_texture(p.sprite.animation,p.sprite.frame)
			still.flip_h = p.sprite.flip_h
			still.offset = p.sprite.offset
			echo = still
		add_child(echo)
		echo.material = echo_ink
		echo.top_level = true
		echo.global_transform = p.motion.global_transform if p.motion.visible else p.sprite.global_transform
		echo.modulate = Color(tint(),.45)
		var tw := echo.create_tween()
		tw.tween_property(echo,"modulate:a",0.,.19)
		tw.tween_callback(echo.queue_free)
	queue_redraw()


func tint(phase := 0.) -> Color:
	return Color.from_hsv(fposmod(clock*.65+phase,1.),.72,1.) if bright else Flow.COLORS[grade]


func _draw():
	if ribbon.size()>=2:
		var step := ribbon[0]-ribbon[ribbon.size()-1]
		var foot := to_local(ribbon[0])
		if step.length()>4.:
			var heading := step.normalized()
			if grade>=2:
				for strand in (3 if bright else 2):
					var color := tint(.31*strand)
					for j in range(1,ribbon.size()):
						var fade := 1.-float(j)/ribbon.size()
						var shift := Vector2(0,-10.-strand*17.)
						var a := to_local(ribbon[j-1])+shift
						var b := to_local(ribbon[j])+shift
						draw_line(a,b,Color(color,fade*.24),10.*fade,true)
						draw_line(a,b,Color(color,fade*.95),4.*fade,true)
			for j in (9 if skid_time>0. else 4):
				var u := fposmod(clock*4.+j*.273,1.)
				var at := foot-heading*u*54.+Vector2(9.*sin(j*4.),-sin(u*PI)*(5.+j*3.))
				draw_line(at,at-heading*9.,Color(tint(),1.-u),2.5,true)
		if grade in [4,6]:
			for wing in [-1,1]:
				var chain := PackedVector2Array()
				for j in 7:
					var x: float = wing*(37.+17.*sin(floorf(clock*19.)+j*7.))
					chain.append(foot+Vector2(x,-24.-16.*j))
				draw_polyline(chain,Color(tint(.38),.35),6.,true)
				draw_polyline(chain,Color(tint(.38).lightened(.3),.9),2.,true)
	for w in waves:
		var t: float = w[1]/.32
		draw_set_transform(to_local(w[0]),0.,Vector2(1,.5))
		var r := RADIUS*(1.-pow(1.-t,3))
		draw_circle(Vector2.ZERO,r,Color("ff43ac",.12*(1.-t)))
		draw_arc(Vector2.ZERO,r,0.,TAU,48,Color("66fbff",1.-t),6.,true)
		draw_arc(Vector2.ZERO,r*.87,0.,TAU,48,Color("ff43ac",1.-t),3.,true)
	for c in cuts:
		var t: float = c[1]/.32
		draw_set_transform(to_local(c[0]),c[2]+t*.7-.35,Vector2(.63,1.))
		for i in 3:
			var at := Vector2(-58.+t*52.-i*9.,0.)
			draw_arc(at,85.,-1.25,1.25,22,Color(tint(i*.31),1.-t),8.-i*2.,true)
