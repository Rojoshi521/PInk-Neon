extends Node2D
## Positions for damage stay on the physics plane. Only the drawing is
## lifted so that ground and bridge hazards can occupy the same tile.
const ISO := Vector2(1,.5)
const TICK := .5
const TYPES := {
	"transformer":{"color":"69f3ff","radius":300.,"damage":32.,"note":"Discharges into connected water and heated metal"},
	"drum": {"color":"83baff","radius":268.,"damage":32.,"note":"Knocks enemies back and staggers them"},
	"chemical": {"color":"ff55a3","radius":270.,"damage":18.,"note":"Breaks armor and boosts damage taken for 6s"},
	"fuel": {"color":"46ffe9","radius":355.,"damage":110.,"note":"Heavy blast • ignites oil and chains to nearby barrels"},
	"fire": {"color":"ff7239","radius":205.,"damage":28.,"note":"Ignites oil and leaves burning ground for 4s","time":4.,"tick":10.},
	"frost": {"color":"75dbff","radius":255.,"damage":18.,"note":"Freezes enemies • shorter freeze on elites and bosses"},
	"toxic": {"color":"b7fc43","radius":238.,"damage":18.,"note":"Poison gas slows and damages enemies for 5s","time":5.,"tick":6.},
}
var kind := "drum"
var lift := 0.
var player_credit := false
var chain := {}
var age := 0.
var ticks := 0
var radius: float
var tint: Color
var duration: float


static func damage_barrels(source: Node2D, center: Vector2, r: float, level: float, damage: float, credit := false, origin_chain := {}) -> void:
	var street := source.get_tree().get_first_node_in_group("street_terrain")
	if not origin_chain and street and street.get_world_2d()==source.get_world_2d():
		origin_chain = street.reactions.begin(street.world_key(center),credit)
	if damage <= 0:
		return
	# The cell picker renders separate worlds in the same SceneTree.
	for target in source.get_tree().get_nodes_in_group("breakable_barrel"):
		if target.get_world_2d() == source.get_world_2d():
			if origin_chain and street and not street.reactions.valid(origin_chain,street.world_key(target.global_position)): continue
			target.blast_hit(center,r,level,damage,credit,origin_chain)


func _ready() -> void:
	var spec: Dictionary = TYPES[kind]
	radius = spec.radius
	if player_credit:
		var rider = get_tree().get_first_node_in_group("player")
		if rider and rider.get("sets") and rider.sets.pair(10):
			radius *= 1.15
			spec = spec.duplicate()
			spec.damage *= rider.sets.reaction_mult()
	tint = Color(spec.color)
	duration = spec.get("time",0.)
	z_as_relative = false
	z_index = 21
	var mat := CanvasItemMaterial.new()
	mat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	material = mat
	var audio = get_node_or_null("/root/EnemyAudio")
	if audio:
		audio.play(self,"h3_blast",audio.Lane.SPECIAL,.055,.86 if kind=="fuel" else 1.18)
	var ground := global_position + Vector2.DOWN*lift
	var street := get_tree().get_first_node_in_group("street_terrain")
	if street and street.get_world_2d()==get_world_2d():
		chain = street.reactions.barrel(self,ground,chain)
		if chain: damage_barrels(self,ground,radius,lift,spec.damage,player_credit,chain)
	else:
		damage_barrels(self,ground,radius,lift,spec.damage,player_credit)
	_pulse(spec.damage,true)


func _pulse(amount: float, initial: bool) -> void:
	var ground := global_position + Vector2.DOWN*lift
	var info := {"kind":"barrel","player":player_credit,"source_name":"Transformer" if kind=="transformer" else kind.capitalize()+" barrel","environment":true,"chain":chain}
	amount *= chain.get("multiplier",1.)
	info.incendiary = kind in ["fire","fuel","drum"]
	info.electric = kind=="transformer"
	info.impact = kind
	info.crack = kind=="chemical" and initial
	var city := get_tree().get_first_node_in_group("mutation_city")
	if player_credit and city and city.amplified(ground): amount *= 1.5
	for foe in get_tree().get_nodes_in_group("npc"):
		if foe.get("dead")==true or not foe.has_method("hit") or foe.get_world_2d()!=get_world_2d():
			continue
		var height: float = foe.height if "height" in foe else 0.
		var delta_pos: Vector2 = foe.global_position-ground
		if absf(height-lift)>26. or (delta_pos/ISO).length_squared()>radius*radius:
			continue
		var dir := delta_pos.normalized()
		if dir == Vector2.ZERO:
			dir = Vector2.RIGHT
		if kind=="chemical":
			if "armor_break_timer" in foe:
				foe.armor_break_timer = maxf(foe.armor_break_timer,6.)
			if "weak_timer" in foe:
				foe.weak_timer = maxf(foe.weak_timer,6.)
		if kind=="toxic" and "stasis_timer" in foe:
			foe.stasis_timer = maxf(foe.stasis_timer,TICK+.15)
		foe.hit(amount,foe.global_position-Vector2.DOWN*(height+80),dir,info)
		if not initial or not is_instance_valid(foe) or foe.get("dead")==true:
			continue
		var elite: bool = foe.get("is_boss")==true or foe.get("is_elite")==true
		if kind=="drum" and foe.has_method("stagger"):
			foe.stagger(.25 if elite else .65,dir*(290. if elite else 650.))
		if kind=="frost" and "frozen_time" in foe:
			var seconds := .65 if elite else 2.
			foe.frozen_time = maxf(foe.frozen_time,seconds)
			if "height" in foe:
				load("res://scripts/effects/passive_fx.gd").freeze(foe,seconds)


func _process(delta: float) -> void:
	age += delta
	while (ticks+1)*TICK <= minf(age,duration):
		ticks += 1
		_pulse(TYPES[kind].tick,false)
	if age >= maxf(.55,duration):
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	if duration>0:
		_field()
	if age>=.545:
		return
	var t := maxf(.01,age/.55)
	var fade := 1.-t
	var r := radius*(1.-fade*fade)
	draw_set_transform(Vector2.ZERO,0,ISO)
	draw_circle(Vector2.ZERO,r,Color(tint,.25*fade))
	draw_arc(Vector2.ZERO,r,0,TAU,48,Color(tint,.33*fade),19.*fade+2,true)
	draw_arc(Vector2.ZERO,r,0,TAU,48,Color(tint.lightened(.6),fade),2.+7.*fade,true)
	if kind=="drum":
		for i in 10:
			var a := i*TAU/10
			var axis := Vector2.from_angle(a)
			var side := axis.orthogonal()*16.
			var back := axis*maxf(0.,r-33.)
			draw_polyline([back-side,back+axis*17.,back+side],Color(tint.lightened(.6),fade),6.,true)
			draw_arc(Vector2.ZERO,r*.64,a-.22,a+.22,10,Color(tint,fade),5.,true)
	if kind=="frost":
		for i in 6:
			var a := i*TAU/6
			var joint := Vector2.from_angle(a)*r*.48
			draw_line(Vector2.ZERO,joint*1.95,Color(tint.lightened(.5),fade),5.,true)
			for side in [-1,1]:
				draw_line(joint,joint+Vector2.from_angle(a+side*.83)*r*.4,Color(tint,fade),4.,true)
	draw_set_transform(Vector2.ZERO,0,Vector2.ONE)
	var core := Vector2.UP*(45.+30.*t)
	for i in range(4,0,-1):
		draw_circle(core,(14.+i*24.)*fade,Color(tint,.52*fade/i))
	if kind=="fuel":
		for i in 14:
			var dir := Vector2.from_angle(i*TAU/14)
			var side := dir.orthogonal()*29.*fade
			var tip := core+dir*Vector2(1.,.72)*r*(.38+.28*(i%2))
			draw_colored_polygon([core-side,tip,core+side],Color(tint,.87*fade))
			draw_line(core,core.lerp(tip,.79),Color("dcffff",fade),3.,true)
		draw_circle(core,61.*fade,Color("d6ffff",fade))
	if kind=="chemical":
		for i in 6:
			var a := i*TAU/6
			var start := core+Vector2.from_angle(a)*r*.28
			var shard := PackedVector2Array()
			for j in 6:
				shard.append(start+Vector2.from_angle(j*TAU/6+t)*30.*fade)
			draw_colored_polygon(shard,Color(tint,.35*fade))
			shard.append(shard[0])
			draw_polyline(shard,Color("ffb0ef",fade),3.,true)
	for i in 16:
		var axis := Vector2.from_angle(i*2.4)*ISO
		var p := axis*r*(.46+.17*(i%4))-Vector2.DOWN*(fade*56.+sin(t*PI)*(24.+i%6*14))
		if kind=="chemical" or kind=="toxic":
			draw_circle(p,4.+6.*fade,Color(tint,fade))
			draw_circle(p-Vector2(2,3),2.,Color(Color.WHITE,fade))
		elif kind=="frost":
			var foot := axis*r*.86
			var tip := foot+Vector2(axis.x*20,-(30.+i%4*18)*sin(t*PI))
			draw_colored_polygon([foot+Vector2.LEFT*10,tip,foot+Vector2.RIGHT*10],Color(tint,fade))
			draw_line(foot,tip,Color("d1fbff",fade),2.,true)
		else:
			draw_line(p,p-axis*fade*(60. if kind=="fuel" else 29.),Color(tint,fade),5.*fade+1,true)
		if i%3==0:
			draw_set_transform(p,i+age*11,Vector2.ONE)
			draw_rect(Rect2(-7,-4,14,8),Color("7386a8",fade))
			draw_set_transform(Vector2.ZERO,0,Vector2.ONE)


func _field() -> void:
	var a := minf(1.,(duration-age)*2.)
	draw_set_transform(Vector2.ZERO,0,ISO)
	draw_circle(Vector2.ZERO,radius,Color(tint,.12*a))
	draw_arc(Vector2.ZERO,radius,0,TAU,52,Color(tint,.62*a),2.5,true)
	draw_set_transform(Vector2.ZERO,0,Vector2.ONE)
	for i in 28:
		var t := fmod(age*(1.9 if kind=="fire" else .72)+i*.37,1.)
		var p := Vector2.from_angle(i*2.4)*ISO*radius*sqrt((i+.5)/28.)
		var fade := a*sin(t*PI)
		if kind=="fire":
			var tip := p+Vector2(9.*sin(age*7+i),-22.-40.*t)
			draw_circle(p+Vector2.UP*10,25.,Color(tint,.16*fade))
			draw_colored_polygon([p-Vector2(8,0),p-Vector2(13,14),p-Vector2(6,10),tip,
				p+Vector2(11,-16),p+Vector2(7,0)],Color(tint,.94*fade))
			draw_colored_polygon([p-Vector2(5,0),p.lerp(tip,.56),p+Vector2(5,0)],Color("ffda61",fade))
		else:
			p += Vector2(10*sin(i+age*2),-56*t)
			draw_circle(p,15.+23*t,Color(tint,.13*fade))
			draw_circle(p,3.+4*t,Color(tint,.7*fade),false,2.,true)
