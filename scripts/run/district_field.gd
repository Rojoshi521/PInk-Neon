extends Node2D
const CB = preload("res://scripts/map/cell_builder.gd")
const Art = preload("res://scripts/map/city_art.gd")
const COURSE := [Vector2(1,7),Vector2(1,1),Vector2(7,1),Vector2(4,4)]
const MUSIC := {"sakura":[100,330],"meat":[150,110],"net":[135,294],"club":[120,220],"growth":[90,147],"sky":[160,247],"zero":[60,55]}
const ISO := Vector2(1,.5)
var host
var id: String
var tint: Color
var actor
var elapsed := 0.
var checkpoint := 0
var beat := -1
var lock := Vector2.ZERO
var fired_at := Vector2.ZERO
var flash := 0.
var cooldown := 0.
var lamps := []
var dancers := []
var overlay: ShaderMaterial

static func cell(key: String, data: Array) -> Dictionary:
	var c := {"id":"hidden/"+key,"name":data[0],"theme":data[2],"spot":Vector2(7,7),"size":Vector2i(9,9),
		"shape":"boss","focus":"centre","special":{},"turns":{},"props":[]}
	for x in 9:
		for y in 9:
			var p := Vector2i(x,y)
			match key:
				"sakura": c.special[p] = "rain" if x==4 or y==4 else "roof"
				"meat": c.special[p] = "grille" if x%3==1 else "steel"
				"net": c.special[p] = "blue" if x%3==0 or y%3==0 else "squares"
				"club": c.special[p] = "marble" if (x+y)%2==0 else "rain"
				"growth": c.special[p] = "grime" if x*y%2==0 else "crack"
				"sky": c.special[p] = "metal" if x%2==0 else "tar"
				"zero": c.special[p] = "marble" if (x+y)%3==0 else "plate"
	for xy in [Vector2(.3,4),Vector2(4,.3),Vector2(8,4),Vector2(4,8)]:
		if key!="sky": c.props.append(["Streetlamp",xy.x,xy.y,0,xy.x>xy.y])
	var kit: String = {"sakura":"bench","meat":"cargo","net":"power","club":"booth","growth":"cooler","zero":"case","sky":"vent"}[key]
	for xy in [Vector2(.35,.35),Vector2(7.9,.35),Vector2(.35,7.9)]:
		c.props.append(["kit:"+kit,xy.x,xy.y,1,int(xy.x>xy.y)])
	if key=="meat": c.props.append_array([["kit:power",3,5,1,0],["kit:power",5,3,1,1]])
	if key=="net": c.props.append_array([["rise:market1",.6,4,1,0],["rise:steps1",2.1,4,1,3]])
	return c

func _ready():
	actor = host.d._player()
	z_index = -6
	for lamp in get_tree().get_nodes_in_group("light_fixture"):
		if get_parent().is_ancestor_of(lamp) and lamp.has_method("set_grid"):
			lamps.append(lamp)
			lamp.set_grid(false,{"sakura":"pink","meat":"red","net":"blue","club":"purple","growth":"green","zero":"blue"}[id])
	var art: Array = {"sakura":["sakura","ramen"],"meat":["factory","plant"],"net":["server","holo"],"club":["club","arcade"],"growth":["plant","sakura"],"sky":["tickets","holo"],"zero":["office","hq"]}[id]
	for i in 10:
		var point := CB.tile_pos(-1.,i%5*2.) if i<5 else CB.tile_pos(i%5*2.,-1.)
		var building := Art.sprite(art[i%2],340)
		building.position = point
		if id=="growth": building.modulate = Color(.36,1,.48)
		if id=="net": building.modulate = Color(.28,.81,1,.74)
		if id=="zero": building.skew = .3*sin(i*7.)
		get_parent().add_child(building)
	if id=="club":
		for i in 6:
			var dancer := AnimatedSprite2D.new()
			dancer.sprite_frames = actor.sprite.sprite_frames
			dancer.play("walk_s")
			dancer.modulate = Color(.8,.35,1,.5)
			dancer.position = CB.tile_pos(.1,1+i) if i%2==0 else CB.tile_pos(1+i,.1)
			get_parent().add_child(dancer)
			dancers.append(dancer)
	if id=="zero":
		var layer := CanvasLayer.new()
		layer.layer = 1
		add_child(layer)
		var rect := ColorRect.new()
		rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		overlay = ShaderMaterial.new()
		overlay.shader = Shader.new()
		overlay.shader.code = """shader_type canvas_item;
uniform sampler2D image:hint_screen_texture,filter_nearest;
uniform vec2 rider;
uniform vec3 neon: source_color;
void fragment(){
 vec2 uv=SCREEN_UV;
 float band=step(.975,sin(uv.y*112.+TIME*5.));
 uv.x+=.004*band*sin(TIME*12.);
 vec3 rgb=texture(image,uv).rgb;
 float v=dot(rgb,vec3(.3,.6,.1));
 float distance_to_rider=length((SCREEN_UV-rider)*vec2(2304.,1080.));
 float mask=1.-smoothstep(65.,105.,distance_to_rider);
 COLOR=vec4(mix(vec3(v),rgb+neon*.21,mask),1.);
}"""
		overlay.set_shader_parameter("neon",Run.CHARACTERS[Run.character].accent)
		rect.material = overlay
		layer.add_child(rect)

func style_enemy(e):
	e._set_state(e.State.CHASE)

func status() -> String:
	var line: String = host.DATA[id][0].to_upper()
	match id:
		"club": return line+"   /   DODGE   %d / 32" % clampi(beat,0,32)
		"sky": return line+"   /   GATES %d / 4     %.1f s" % [checkpoint,maxf(0,25.-elapsed)]
		"meat": line += "   /   WAVE %d / 3" % (host.wave+1)
	return line+"   /   %d LEFT" % host.d.alive.size()

func _hit(damage: float):
	if cooldown<=0 and actor.dash_timer<=0:
		cooldown = .55
		actor.hit(damage,actor.global_position-Vector2(0,actor.height+90),Vector2.ZERO,{"kind":"hazard"})

func _car(i: int) -> Vector2:
	var lane := 1.+3.*(i%3)
	var x := fposmod(elapsed*(3.3+.36*i)+i*2.17,11.)-1.
	return CB.tile_pos(x,lane) if i<3 else CB.tile_pos(lane,8.-x)

func _pool(i: int) -> Vector2:
	return CB.tile_pos(4,4)+Vector2.RIGHT.rotated(i*TAU/5.+elapsed*.33)*ISO*(495.+155.*sin(i+elapsed))

func _process(delta):
	if host.resolving or actor.dead: return
	elapsed += delta
	flash -= delta
	cooldown -= delta
	var pos: Vector2 = to_local(actor.global_position)
	var tick := floori(elapsed*MUSIC[id][0]/60.)
	if id=="club" and host.d.music.boss and host.d.music.boss.playing:
		var audio = host.d.music.boss
		var t: float = audio.get_playback_position()+AudioServer.get_time_since_last_mix()
		tick = floori((t+4.*roundf((elapsed-t)/4.))*2.)
	if tick>beat:
		beat = tick
		if id=="sakura" and beat%3==0:
			for i in lamps.size(): lamps[i].set_grid(false,["pink","orange","green","blue","red","purple"][(beat/3+i)%6])
		if id=="club":
			if beat>0 and beat%4==0:
				flash = .2
				fired_at = lock
				var dist := (pos-lock)/ISO
				if absf(dist.x)<98 or absf(dist.y)<105:
					_hit(24)
				MenuAudio.play("beacon")
			if beat%4==0: lock = pos
			if id=="club" and beat>=32 and not actor.dead:
				host.finish(true)
				return
	match id:
		"zero":
			overlay.set_shader_parameter("rider",(actor.get_global_transform_with_canvas().origin-Vector2(0,78))/get_viewport_rect().size)
		"club":
			for i in dancers.size(): dancers[i].rotation = .17*sin(TAU*elapsed*2.+i)
		"growth":
			for e in host.d.alive:
				e.health = minf(e.max_health,e.health+delta*e.max_health*.025)
				e.nameplate.health = e.health
			for i in 5:
				if ((pos-_pool(i))/ISO).length()<176: _hit(10)
		"sky":
			if elapsed>=25:
				host.finish(false)
				return
			for i in 6:
				if ((pos-_car(i))/ISO).length()<120: _hit(17)
			if not actor.dead and ((pos-target())/ISO).length()<162:
				checkpoint += 1
				MenuAudio.play("upgrade")
				if checkpoint==4:
					host.finish(true)
					return
	queue_redraw()

func target() -> Vector2:
	var p: Vector2 = COURSE[mini(checkpoint,3)]
	return CB.tile_pos(p.x,p.y)

func _draw():
	var outline := CB.outline(Vector2i(9,9))
	draw_colored_polygon(outline,Color(tint,.08))
	for i in 9:
		var a := CB.tile_pos(i,0)
		var b := CB.tile_pos(i,8)
		if id in ["net","sky","meat","zero"]:
			draw_dashed_line(a,b,Color(tint,.55),4,38)
			if id=="net" or id=="zero": draw_line(CB.tile_pos(0,i),CB.tile_pos(8,i),Color(tint,.47),3)
		if id=="sakura":
			for k in 6:
				var start := a+Vector2(k*12-36,-300+fmod(270*elapsed+k*31,270.))
				draw_line(start,start+Vector2(0,80),Color(tint,.45),6)
		if id=="meat" and i%3==1:
			for j in 9:
				var p := a.lerp(b,fposmod(j+elapsed*1.8,9.)/9.)
				draw_polyline(PackedVector2Array([p+Vector2(0,-24),p,p+Vector2(46,0)]),tint,6)
		if id=="club":
			for j in 9:
				var p := CB.tile_pos(i,j)
				draw_colored_polygon(PackedVector2Array([p+Vector2(0,-63),p+Vector2(126,0),p+Vector2(0,63),p-Vector2(126,0)]),Color(tint,.22+.21*cos(elapsed*TAU*2-i-j)))
	if id=="sakura":
		for i in 86:
			var p := CB.tile_pos(fposmod(i*3.33+elapsed*.42,9.),fposmod(i*2.41+elapsed*.33,9.))
			draw_line(p,p+Vector2(10,5*sin(i+elapsed)),tint,6)
	if id=="growth":
		for i in 5:
			draw_set_transform(_pool(i),0,ISO)
			draw_circle(Vector2.ZERO,176,Color(tint,.34))
			draw_arc(Vector2.ZERO,176,0,TAU,48,tint,7)
			for j in 9: draw_circle(Vector2.RIGHT.rotated(j*2.)*130,6.+4.*sin(elapsed*6+j),tint)
	if id=="sky":
		for i in 6:
			var p := _car(i)
			draw_set_transform(p,(-.46 if i>=3 else .46)+(PI if i>=3 else 0.))
			draw_line(Vector2(-320,0),Vector2.ZERO,Color(tint,.4),14)
			draw_colored_polygon(PackedVector2Array([Vector2(-89,-25),Vector2(47,-31),Vector2(99,-4),Vector2(76,24),Vector2(-75,24)]),Color("321e47"))
			draw_rect(Rect2(-51,-25,88,34),Color("4ddcff"))
			draw_rect(Rect2(63,-12,21,23),Color.WHITE)
		draw_set_transform(target(),0,ISO)
		draw_arc(Vector2.ZERO,162,0,TAU,48,tint,14)
		draw_string(ThemeDB.fallback_font,Vector2(-30,36),str(checkpoint+1),0,-1,106,Color.WHITE)
	if id=="club":
		var fire := flash>0
		var aim := fired_at if fire else lock
		for dir in [Vector2.RIGHT,Vector2.DOWN]:
			draw_line(aim-1600*dir,aim+1600*dir,Color(tint,.28),190 if dir==Vector2.DOWN else 102)
			draw_line(aim-1600*dir,aim+1600*dir,Color.WHITE if fire else tint,20 if fire else 5)


func score() -> AudioStreamWAV:
	var s := AudioStreamWAV.new()
	s.mix_rate = 16000
	s.format = AudioStreamWAV.FORMAT_16_BITS
	s.loop_mode = AudioStreamWAV.LOOP_FORWARD
	var step: float = 60./MUSIC[id][0]
	s.loop_end = roundi(step*8*s.mix_rate)
	var samples := PackedByteArray()
	samples.resize(s.loop_end*2)
	for i in s.loop_end:
		var t := float(i)/s.mix_rate
		var k := fmod(t,step)
		var f: float = MUSIC[id][1]*[1.,1.5,1.2,2.,1.,1.125,1.5,.75][int(t/step)%8]
		var a := TAU*f*t
		var signal_value := .4*sin(300*k+12*(1-exp(-55*k)))*exp(-12*k)+.27*sin(a*.25+sin(20*k))*exp(-4*k)+.24*sin(a+sin(a*2)*.8)*exp(-8*fmod(k,step*.5))
		if id=="zero": signal_value = .3*sin(a+sin(4*t))+.23*sin(a*1.017)+.14*sin(159*t)
		samples.encode_s16(i*2,int(signal_value*26500))
	s.data = samples
	return s

