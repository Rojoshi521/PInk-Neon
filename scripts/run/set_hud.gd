extends CanvasLayer
## A non-interactive layer so overlapping recipes can resolve while a picker is paused.
const Art = preload("res://scripts/run/set_art.gd")
const Metro = preload("res://scripts/metro_ui.gd")
const RED := Color("ff4665")
const DARK := Color("130d20ef")
var s
var canvas := Control.new()
var mono := ColorRect.new()
var pending := []
var number := 0
var elapsed := 0.
var step := 0
var generation := -1
var alert := false


func _ready():
	s = get_parent()
	layer = 49
	process_mode = Node.PROCESS_MODE_ALWAYS
	generation = Run.set_run
	for node in [mono,canvas]:
		node.mouse_filter = Control.MOUSE_FILTER_IGNORE
		node.set_anchors_preset(Control.PRESET_FULL_RECT)
		add_child(node)
	mono.visible = false
	canvas.draw.connect(paint)
	Run.set_completed.connect(complete)


func complete(n: int):
	if generation!=Run.set_run: reset()
	pending.append(n)


func reset():
	generation = Run.set_run
	number = 0
	pending.clear()
	alert = false
	canvas.queue_redraw()


func _process(delta: float):
	if generation!=Run.set_run: reset()
	var active: bool = s.stand>0. and not s.p.dead and not get_tree().paused
	if active and not mono.material:
		var mat := ShaderMaterial.new()
		mat.shader = Shader.new()
		mat.shader.code = """shader_type canvas_item;
uniform sampler2D frame : hint_screen_texture, repeat_disable, filter_nearest;
void fragment(){
	vec3 rgb = texture(frame,SCREEN_UV).rgb;
	float grey = dot(rgb,vec3(.3,.59,.11));
	float edge = smoothstep(.27,.7,length(SCREEN_UV-.5));
	COLOR = vec4(vec3(grey)*.88 + vec3(.42,.0,.05)*edge,1.);
}"""
		mono.material = mat
	mono.visible = active
	if number and (elapsed>2.65 or not Run.chip_set(number)):
		number = 0
		canvas.queue_redraw()
	if not number and pending:
		number = pending.pop_front()
		elapsed = 0.
		step = 0
	if number:
		elapsed += delta
		if step<4 and elapsed>step*.13:
			var pitch := (.76 if number>=35 else 1.)*(1.+.03*(number%5))
			MenuAudio.play("slot" if step<3 else "upgrade",pitch*[.82,1.,1.22,1.05][step])
			step += 1
	var warning: bool = s.hunt_warning>s.time and not s.p.dead and not get_tree().paused
	if warning and not alert: MenuAudio.play("reveal",.68)
	alert = warning
	var needs: bool = number or alert or active or (s.bank>0. or s.cores) and not get_tree().paused and not s.p.dead
	canvas.visible = needs
	if needs: canvas.queue_redraw()


func label(text: String,at: Vector2,px: int,col: Color,width: float):
	while px>13 and Metro.font().get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x>width: px -= 1
	canvas.draw_string(Metro.font(),at,text,HORIZONTAL_ALIGNMENT_CENTER,width,px,col)


func paint():
	var mid := canvas.size.x*.5
	if number:
		banner(Vector2(mid,97.))
	if get_tree().paused or s.p.dead: return
	if s.stand>0.:
		for foe in s.foes():
			var at: Vector2 = foe.get_global_transform_with_canvas() * Vector2(0,-foe.height-92.)
			canvas.draw_arc(at,32.,0.,TAU,28,RED,2.)
		canvas.draw_rect(Rect2(mid-360.,194.,720.,78.),DARK)
		label("DEATH WISH    /    %.1f s" % s.stand,Vector2(mid-350.,228.),32,RED,700.)
		label("%d / 5 KILLS      OR      %d / 10%% BOSS HP" % [s.saves,int(s.boss_damage*10.)],Vector2(mid-350.,255.),19,Color.WHITE,700.)
	elif alert:
		var pos := Vector2(canvas.size.x-404.,264.)
		canvas.draw_rect(Rect2(pos,Vector2(368,118)),DARK)
		canvas.draw_rect(Rect2(pos,Vector2(368,4)),RED if sin(s.time*15.)>0. else Metro.ROUTE[1])
		var sprite = s.p.sprite
		var image = sprite.sprite_frames.get_frame_texture(sprite.animation,sprite.frame)
		if image: canvas.draw_texture_rect(image,Rect2(pos+Vector2(6,8),Vector2(92,102)),false,Color("ffaac5"))
		label("W A N T E D",pos+Vector2(95,42),28,RED,260.)
		label("HUNTER INBOUND" if not is_instance_valid(s.hunter) else "HUNTER ON SITE",pos+Vector2(97,74),20,Color.WHITE,260.)
		label("CONTRACT   %02d" % (Run.hunter_wins+1),pos+Vector2(97,98),16,Metro.ROUTE[2],260.)
	var buffs := []
	if s.bank>0.: buffs.append("RESERVE +%d" % ceili(s.bank))
	for i in s.cores: buffs.append("%s  %ds" % [s.CORES[i].to_upper(),ceili(s.cores[i]-s.time)])
	if buffs:
		var pos := Vector2(42,271)
		for item in buffs:
			canvas.draw_rect(Rect2(pos,Vector2(190,29)),DARK)
			label(item,pos+Vector2(0,21),16,Metro.ROUTE[4],190.)
			pos.y += 31.


func banner(mid: Vector2):
	var colors := Art.colors(number)
	var tint: Color = colors[0]
	var appear := smoothstep(.24,.53,elapsed)
	mid.y -= 180.*smoothstep(2.37,2.65,elapsed)
	if number>=35: mid.x += 5.*sin(elapsed*63.)
	var width := 160.+520.*appear
	var box := Rect2(mid-Vector2(width*.5,62),Vector2(width,124))
	Metro.frame(canvas,box,11)
	var center := mid-Vector2(244.*appear,0)
	for i in colors.size():
		var a := elapsed*3.+TAU*i/colors.size()
		canvas.draw_arc(center,52.,a,a+5.9/colors.size(),30,colors[i],4.)
	if appear>.95:
		label("SET COMPLETE     /     3 OF 3",mid+Vector2(-163,-21),18,tint,460.)
		label(Run.Sets.ALL[number][0].to_upper(),mid+Vector2(-163,16),28,Metro.WHITE,460.)
		label("H    /    SETS",mid+Vector2(-163,42),16,Color("c5b2dc"),460.)
	if elapsed>.34: Art.emblem(canvas,center,number,45.,elapsed)
	if elapsed<.48:
		for i in 3:
			var dir := Vector2.from_angle(elapsed*5.+TAU*i/3.)
			Art.chip(canvas,Run.Sets.ALL[number][1][i],center+dir*144.*(1.-elapsed/.48),21.)
	elif elapsed<1.:
		for i in 16:
			var dir := Vector2.from_angle(TAU*i/16.)
			var pos := center+dir*(54.+(elapsed-.48)*82.)
			canvas.draw_line(pos,pos+dir*(1.-elapsed)*36.,colors[i%colors.size()],3.)
