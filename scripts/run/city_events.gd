extends Node2D
## The director owns the event and its world effects for one city wave.
const CB = preload("res://scripts/map/cell_builder.gd")
const Text = preload("res://scripts/effects/float_text.gd")
const EVENTS := {
	"blackout":["BLACKOUT","Streetlights offline / Enemy sight -40%",Color("96baff"),"dark"],
	"lockdown":["CORPORATE LOCKDOWN","Stations sealed / Two guards / +25 Scrap on clear",Color("ff995a"),"contract"],
	"rush":["RUSH HOUR","More henchmen / Enemies move 25% faster",Color("ffe266"),"route"],
	"storm":["NEON STORM","Dodge the rings / Lightning hits both sides",Color("da91ff"),"tune"],
	"supply":["SUPPLY DROP","Collect the crate for 30 Scrap and 25% health",Color("59ffce"),"bonus"],
	"blood":["BLOOD MOON","Incoming damage +30% / Heal 5% per kill",Color("ff526b"),"beacon"]
}
const RADIUS := 205.
const WARNING := 1.6
var rng := RandomNumberGenerator.new()
var active := ""
var actor
var director
var time := 0.
var countdown := 0.
var point := Vector2.ZERO
var lift := 0.
var supply_available := false
var flash := 0.


func roll(wave: int, percent: float) -> String:
	if wave <= 1 or wave in Run.Difficulty.BOSSES or rng.randf()*100. >= percent:
		return ""
	return EVENTS.keys()[rng.randi_range(0,EVENTS.size()-1)]


func begin(owner_director, id: String, roster: Array):
	director = owner_director
	actor = director._player()
	active = id
	time = 0.
	flash = 0.
	if id == "":
		return
	z_index = 25
	z_as_relative = false
	MenuAudio.play(EVENTS[id][3])
	match id:
		"lockdown":
			roster.append_array(["h2","h2"])
		"rush":
			for i in clampi(ceili(roster.size()*.4),2,6):
				roster.append("h1")
		"supply":
			supply_available = true
			_place_supply()
		"blood":
			actor.set_meta("blood_moon",true)
		"storm":
			countdown = 4.
	queue_redraw()


func modify(foe):
	if active == "blackout":
		foe.sight_range *= .6
	elif active == "rush":
		foe.set_meta("rush_hour",true)


func finish():
	if active == "lockdown":
		Run.scrap += 25
		director.stations.notice("Lockdown lifted   /   +25 Scrap")
	if active == "blood":
		actor.remove_meta("blood_moon")
	active = ""
	supply_available = false
	queue_redraw()


func _place_supply():
	var nav: RID = actor.get_world_2d().navigation_map
	point = actor.global_position
	lift = actor.height
	# Stay on this deck with a direct path. Tight corners fall back to the player.
	var angle := rng.randf()*TAU
	for i in 24:
		var offset := Vector2.RIGHT.rotated(angle+i*TAU/12.)*Vector2(1,.5)*(500 if i<12 else 265)
		var want := point+offset
		var spot := NavigationServer2D.map_get_closest_point(nav,want)
		if spot.distance_to(want)>36 or actor.test_move(actor.global_transform,spot-point):
			continue
		var floor_at := CB.WalkableScript.level_height(get_tree(),spot,actor.on_piece)
		if floor_at[1]==actor.on_piece and absf(floor_at[0]-lift)<30:
			point = spot
			lift = floor_at[0]
			return


func _inside(unit, radius: float) -> bool:
	return absf(unit.height-lift)<45 and ((unit.global_position-point)*Vector2(1,2)).length() <= radius


func tick(delta: float):
	if active=="" or actor.dead:
		return
	time += delta
	if supply_available and time>=1. and _inside(actor,115.):
		supply_available = false
		actor.heal(actor.max_health*.25)
		Run.scrap += 30
		MenuAudio.play("reward")
		Text.show_at(director.get_parent(),point-Vector2(0,lift+125),"+30 SCRAP  /  MEDKIT",EVENTS.supply[2],20)
	if active=="storm":
		flash = maxf(0.,flash-delta)
		var previous := countdown
		countdown -= delta
		if previous>WARNING and countdown<=WARNING:
			point = actor.global_position
			lift = actor.height
			MenuAudio.play("denied")
		if countdown<=0:
			countdown = 4.
			flash = .32
			MenuAudio.play("beacon")
			if _inside(actor,RADIUS):
				actor.hit(18.,point-Vector2(0,lift+90),Vector2.ZERO,{"kind":"hazard","source_name":"Environment / city event"})
			for foe in director.alive.duplicate():
				if is_instance_valid(foe) and not foe.dead and _inside(foe,RADIUS):
					foe.hit(115.,foe.global_position-Vector2(0,lift+90),Vector2.ZERO,{"kind":"storm"})
	if active in ["storm","supply"]:
		queue_redraw()


func status() -> String:
	if active=="supply" and not supply_available:
		return "Shipment collected"
	return EVENTS[active][1]


func draw_sky(c: Control):
	if active=="":
		return
	var view := c.get_viewport_rect().size
	var hue: Color = EVENTS[active][2]
	match active:
		"blackout": c.draw_rect(Rect2(Vector2.ZERO,view),Color(.015,.025,.12,.22))
		"blood": c.draw_rect(Rect2(Vector2.ZERO,view),Color(.78,0,.09,.11))
		"storm":
			for i in 65:
				var at := Vector2(fposmod(i*317.-time*165,view.x),fposmod(i*233.+time*920,view.y))
				c.draw_line(at,at+Vector2(-5,27),Color(hue,.36),2)
	for side in [0.,view.x-5.]:
		c.draw_rect(Rect2(side,0,5,view.y),Color(hue,.45+.15*sin(time*3)))


func _draw():
	if not supply_available and not (active=="storm" and (countdown<=WARNING or flash>0)):
		return
	var hue: Color = EVENTS[active][2]
	var at := to_local(point-Vector2(0,lift))
	var radius := 115. if supply_available else RADIUS
	draw_set_transform(at,0,Vector2(1,.5))
	draw_circle(Vector2.ZERO,radius,Color(hue,.19))
	draw_arc(Vector2.ZERO,radius,0,TAU,64,Color("120e26"),11,true)
	draw_arc(Vector2.ZERO,radius,0,TAU,64,hue,5,true)
	if active=="storm" and flash<=0:
		draw_arc(Vector2.ZERO,radius*(1.-countdown/WARNING),0,TAU,64,Color.WHITE,4,true)
	draw_set_transform(at,0,Vector2.ONE)
	if supply_available:
		draw_rect(Rect2(-18,-920,36,920),Color(hue,.19))
		var box := Rect2(-48,-77-725*pow(maxf(0.,1.-time),2),96,74)
		draw_rect(box,Color("092330"))
		draw_rect(box,hue,false,5)
		var center := box.get_center()
		draw_line(center-Vector2(17,0),center+Vector2(17,0),Color.WHITE,10)
		draw_line(center-Vector2(0,17),center+Vector2(0,17),Color.WHITE,10)
		var tip := box.position+Vector2(48,-17+5*sin(time*5))
		draw_polyline([tip+Vector2(-20,-15),tip,tip+Vector2(20,-15)],hue,7,true)
	elif flash>0:
		var bolt := PackedVector2Array([Vector2(80,-1800),Vector2(-45,-540),Vector2(55,-565),Vector2(-40,-210),Vector2(35,-245),Vector2.ZERO])
		draw_polyline(bolt,Color(hue,flash*2.),42,true)
		draw_polyline(bolt,Color.WHITE,11,true)
		draw_circle(Vector2.ZERO,130*flash,hue)

