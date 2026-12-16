extends Node2D
## The skyline, local lighting and weather die with the arena. None of
## these cosmetic lights can grant a player or enemy a light buff.
const CB = preload("res://scripts/map/cell_builder.gd")
const Art = preload("res://scripts/map/city_art.gd")
const Neon = preload("res://scripts/map/street_life_art.gd")
const ISO := Vector2(1,.5)
const SPAN := CB.TILE_W*9
# Secondary light and floor treatment. The rim owns the skyline.
const LIGHT := {
	"sakura":["ffbd75","e2c6eb"],
	"meat":["ff9d27","e59f8e"],
	"net":["72ffed","97c5ed"],
	"club":["ff3894","c495f3"],
	"growth":["dafa5a","a5d9a1"],
	"sky":["7beaff","fff1d0"],
	"zero":["ffffff","b7b9d2"]
}
var field
var id: String
var tint: Color
var accent: Color
var skyline := Node2D.new()
var lights := []
var towers := []
var time := 0.
var redraw_in := 0.


func _ready():
	field = get_parent()
	id = field.id
	tint = field.tint
	var arena = field.get_parent()
	var palette: Array = LIGHT[id]
	accent = Color(palette[0])
	arena.get_node("Floor").modulate = Color(palette[1])
	z_as_relative = false
	z_index = 5
	skyline.z_as_relative = false
	skyline.z_index = -5
	add_child(skyline)
	skyline.draw.connect(_architecture)
	for side in [3,0]:
		towers.append_array(arena.get_node("Rim").borders[side].towers)
	# Keep ground glow below the danger shapes.
	for i in 6:
		var p := CB.tile_pos([1,4,7,1,4,7][i],[1,0,1,7,8,7][i])
		Art.pool(arena,p,Vector2(1030,710),Color(tint if i%2 else accent,.22))
		lights.append(arena.get_child(-1))
	if id=="sky":
		Art.pool(arena,CB.tile_pos(4,4),Vector2(3300,1650),Color("ffb56038"))
	_process(0.)


func _process(delta: float):
	redraw_in -= delta
	if redraw_in>0: return
	redraw_in = 1./30.
	time = field.elapsed
	var beat: float = time*field.MUSIC[id][0]*TAU/60.
	var pulse: float = field.event.pulse
	for i in lights.size():
		var amount := .18+.055*sin(time*1.6+i)+pulse*.16
		match id:
			"sakura": lights[i].modulate = CB.Elevation.LIGHTS[(maxi(0,field.beat)/3+i)%6]
			"meat": amount += .055*sin(time*18+i)+.04*sin(time*8)
			"net": amount += .15*pow(maxf(0.,cos(beat*.5+i)),5.)
			"club": amount = .24+.17*cos(beat+i*PI)
			"growth": amount += .17 if field.event.relief>0. else 0.
			"sky": lights[i].modulate = Color("75ffbb") if field.event.relief>0 else (accent if i%2 else tint)
			"zero": amount *= .3+.5*absf(sin(time+i))
		lights[i].modulate.a = amount
	if id in ["net","zero"]:
		for i in towers.size():
			var item: Array = towers[i]
			item[0].position = item[1]+Vector2(0,sin(time*1.5+i)*13 if id=="net" else -45.-33.*sin(time+i))
	queue_redraw()
	skyline.queue_redraw()


func _architecture():
	for side in 2:
		var dir := 1 if side==0 else -1
		var c := skyline
		c.draw_set_transform_matrix(Transform2D(Vector2(dir,.5),Vector2.DOWN,Vector2(0,-72)))
		match id:
			"sakura":
				# Festival gate, sagging cable and paper lanterns.
				for x in [180,540,900,1260]:
					c.draw_rect(Rect2(x-12,-221,24,216),Color("59263c"))
					c.draw_rect(Rect2(x-5,-221,6,216),Color("fe765d"))
					c.draw_rect(Rect2(x-70,-221,140,21),Color("26142f"))
					Neon.tube(c,Vector2(x-73,-224),Vector2(x+73,-224),tint)
				for j in 24:
					var a := Vector2(j*58,-193+26*sin(j*PI/6.))
					var b := Vector2((j+1)*58,-193+26*sin((j+1)*PI/6.))
					c.draw_line(a,b,Neon.INK,4)
					if j%2==1:
						var p := a+Vector2(sin(time*2+j)*6,26)
						c.draw_line(a,p,Neon.INK,3)
						c.draw_circle(p,25,Color(accent,.16))
						c.draw_circle(p,17,Color("f35874"))
						c.draw_rect(Rect2(p-Vector2(11,13),Vector2(22,26)),accent)
						for y in [-16,13]:
							c.draw_rect(Rect2(p+Vector2(-12,y),Vector2(24,5)),Neon.INK)
			"meat":
				for y in [-102,-66]:
					c.draw_line(Vector2(0,y),Vector2(SPAN,y),Neon.INK,37)
					c.draw_line(Vector2(0,y),Vector2(SPAN,y),Color("835050"),29)
					c.draw_line(Vector2(0,y-7),Vector2(SPAN,y-7),Color("d68760"),5)
				for i in 9:
					var x := 80+154*i
					Neon.panel(c,Rect2(x-29,-132,58,123),Color("514455"))
					for k in 4:
						c.draw_line(Vector2(x-20,-117+k*19),Vector2(x+20,-117+k*19),accent,7)
					if i%3==1:
						for j in 10:
							var f := fmod(time*.38+j*.1,1.)
							c.draw_circle(Vector2(x+sin(f*4)*39,-136-f*245),23+40*f,Color(.49,.34,.37,.26*(1.-f)))
			"net":
				for i in 17:
					var x := i*84
					var h := 78+41*(i*7%5)
					Neon.panel(c,Rect2(x,-h,66,h),Color("061c3bcc"),Color(tint,.74),2.)
					for j in h/21:
						var p := Vector2(x+10,-14-j*21)
						c.draw_line(p,p+Vector2(42,0),Color(tint,.4),4)
						c.draw_circle(p,4,accent if (j+i+int(time*6))%4==0 else Color("2b6792"))
			"club":
				Neon.tube(c,Vector2(0,-16),Vector2(SPAN,-16),accent,7)
				for i in 42:
					var x := i*33
					var n := 4+roundi(3*sin(i*.61+time*TAU*2))
					for j in n:
						c.draw_rect(Rect2(x,-34-j*14,24,10),tint.lerp(accent,j*.16))
			"growth":
				for i in 62:
					var x := 22*i
					var h := 41+i*71%204
					var tip := Vector2(x+sin(i+time)*13,-h)
					c.draw_line(Vector2(x,8),tip,Color("29504a"),5)
					for j in 4:
						var p := Vector2(x,0).lerp(tip,.4+j*.2)
						var v := Vector2(28 if j%2 else -28,-19)
						c.draw_colored_polygon([p,p+v*.4+Vector2(0,-12),p+v,p+v*.7+Vector2(0,9)],Color("357950") if i%3 else Color("63b96d"))
					if i%4==1: c.draw_circle(tip,6,accent)
			"sky":
				for i in 9:
					var x := i*154+77
					c.draw_line(Vector2(x,-5),Vector2(x,-96),Neon.EDGE,7)
					c.draw_circle(Vector2(x,-100),10,accent if (i-int(time*5))%4==0 else tint)
				for y in [-78,-52,-26]:
					c.draw_line(Vector2(0,y),Vector2(SPAN,y),Color("91c8f5"),3)
			"zero":
				for i in 12:
					var h := 150+62*sin(time*1.3+i)
					c.draw_rect(Rect2(i*115,-h,110,h),Color("080911be"))
					c.draw_rect(Rect2(i*115,-h,110,h),Color("d5e0f6"),false,2.)
					for x in [22,40]:
						c.draw_arc(Vector2(115*i+x,-33),7.,0,TAU,16,Color.WHITE,2.)
		c.draw_set_transform(Vector2.ZERO)


func _draw():
	var mid := CB.tile_pos(4,4)
	var event = field.event
	if id=="sky" and field.checkpoint<4:
		# The next gate must remain readable through passing traffic.
		draw_set_transform(field.target(),0,ISO)
		draw_arc(Vector2.ZERO,162,0,TAU,48,Color("142433"),20)
		draw_arc(Vector2.ZERO,162,0,TAU,48,tint,12)
		var number := str(field.checkpoint+1)
		draw_string_outline(ThemeDB.fallback_font,Vector2(-30,36),number,0,-1,106,12,Color("142433"))
		draw_string(ThemeDB.fallback_font,Vector2(-30,36),number,0,-1,106,Color.WHITE)
		draw_set_transform(Vector2.ZERO)
	if id=="club":
		for i in 4:
			var origin := CB.tile_pos(i*2.4,0)-Vector2(0,260)
			var p := mid+Vector2(sin(time*1.5+i*2)*790,cos(time*.8+i)*310)
			var hue: Color = accent if i%2 else tint
			draw_polygon([origin,p+Vector2(152,0),p-Vector2(152,0)],[Color(hue,.24),Color(hue,.025),Color(hue,.025)])
			draw_set_transform(p,0,ISO)
			draw_circle(Vector2.ZERO,150,Color(hue,.083))
			draw_set_transform(Vector2.ZERO)
	if id=="sakura" and event.fired and event.age<2.1 and event.points:
		var p: Vector2 = event.points[0]
		var bolt := PackedVector2Array([p])
		for i in range(1,12):
			bolt.append(p+Vector2(41*sin(i*4+int(time*18)),-73*i))
		draw_polyline(bolt,Color(tint,.5),26,true)
		draw_polyline(bolt,Color.WHITE,5,true)
	if id=="meat" and event.fired and event.age<2.7:
		for i in 80:
			var f := fmod(time*2.+i*.37,1.)
			var p := CB.tile_pos(event.lane+.28*sin(i),i*.11-.3)
			draw_circle(p-Vector2(0,f*179),25+f*45,Color(1,.74,.55,.35*(1.-f)))
	for i in 160:
		var u := i*3.743
		var v := i*5.291
		var drift := sin(time+u)
		var p := mid+Vector2(fposmod(u*103.,3000.)-1500.,fposmod(v*113.,1920.)-960.)
		match id:
			"sakura":
				p.x += 90.*sin(time*.75+u)
				p.y = fposmod(p.y+time*(98+i%31),1920.)-440.
				var d := Vector2(cos(time*3+v)*9,drift*6)
				draw_line(p-d,p+d,Color("ffbbdbbc"),5,true)
			"meat":
				p.y = fposmod(p.y-time*(135+i%71),1920.)-440.
				p.x += 33*drift
				draw_line(p,p+Vector2(1,5+i%9),Color(accent,.51+.4*drift),2,true)
			"net":
				p.y = fposmod(p.y+time*(250+i%8*45),1920.)-440.
				draw_line(p,p-Vector2(0,49),Color(tint,.19),2,true)
				draw_string(ThemeDB.fallback_font,p,"0" if (i+int(time*3))%3 else "1",0,-1,14,Color(accent,.36))
			"club":
				if i%6==0:
					p.x += drift*145
					draw_circle(p,99+37*drift,Color("c5bbff09"))
			"growth":
				p.y += 43*sin(time*.6+v)
				p.x += drift*60
				draw_circle(p,8,Color(accent,.073))
				draw_circle(p,2+i%3,Color(accent,.45+.4*drift))
				if i%3==0:
					p.y = fposmod(p.y+time*856.,1920.)-440.
					draw_line(p,p+Vector2(-2,41),Color("bafcd33c"),2,true)
			"sky":
				p.x = fposmod(p.x-time*(828+i%7*71),3000.)-1500.
				if i%8==0:
					draw_line(p,p+Vector2(230,0),Color("e9f6ff0a"),78,true)
				else:
					draw_line(p,p+Vector2(58+i%79,-13),Color("fff2da52"),1.7,true)
			"zero":
				p.y = fposmod(p.y-time*(79+i%8*21),1920.)-440.
				draw_rect(Rect2(p,Vector2(2+i%5,4+i%17)),Color(1.,1.,1.,.19+drift*.14))
