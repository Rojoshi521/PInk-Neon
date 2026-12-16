extends Node2D

const ISO := Vector2(1,.5)
const COLORS := [Color("6aff72"),Color("ffa531"),Color("c85eff")]
const RADIUS := 162.
var formula := 0
var origin := Vector2.ZERO
var lift := 0.
var flight := .8 / Run.Pace.PROJECTILE
var age := 0.
var tick := 0.


static func flask(canvas: CanvasItem, p: Vector2, color: Color, angle: float):
	canvas.draw_set_transform(p,angle,Vector2.ONE)
	canvas.draw_circle(Vector2.ZERO,16,Color(color,.29))
	canvas.draw_rect(Rect2(-5,-18,10,13),Color("ffdda2"))
	canvas.draw_rect(Rect2(-7,-21,14,6),Color("63373e"))
	canvas.draw_circle(Vector2.ZERO,11,Color("fff5dc"))
	canvas.draw_circle(Vector2.ZERO,9,color)
	canvas.draw_circle(Vector2(-4,-3),3,Color.WHITE)
	canvas.draw_set_transform(Vector2.ZERO,0,Vector2.ONE)


func _physics_process(delta: float):
	age += delta*(Run.enemy_time if age < flight else 1.)
	if age >= (flight+5.):
		queue_free()
		return
	if age >= flight:
		z_index = 1 if lift>0 else 0
		tick -= delta
		if tick <= 0:
			tick += .25
			_apply()
	queue_redraw()


func _inside(actor) -> bool:
	return not actor.dead and absf(actor.height-lift)<40 and ((actor.global_position-global_position)/ISO).length() <= RADIUS


func _apply():
	var hero = get_tree().get_first_node_in_group("player")
	if hero and _inside(hero):
		match formula:
			0: hero._add_status("poison",5.*Run.enemy_damage_mult(),1.,"The Inventor")
			1: hero._start_debuff("lab_slow",.35,.25)
			2: hero._start_debuff("mutation",.35,.2)
	for ally in get_tree().get_nodes_in_group("npc"):
		if not _inside(ally):
			continue
		match formula:
			0:
				ally.health = minf(ally.max_health,ally.health+ally.max_health*.01)
				ally.nameplate.health = ally.health
			1: ally.buffs["adrenaline"] = .4
			2: ally.buffs["mutation"] = .35


func _draw():
	var end := Vector2.UP*lift
	var color: Color = COLORS[formula]
	var alpha := clampf(((flight+5.)-age)*2,0.,1.)
	draw_set_transform(end,0,ISO)
	draw_circle(Vector2.ZERO,RADIUS,Color(color,.12 if age < flight else .33*alpha))
	draw_arc(Vector2.ZERO,RADIUS,0,TAU,64,Color(color,alpha),3.,true)
	if age < flight:
		var u := age/flight
		draw_arc(Vector2.ZERO,RADIUS*(1.-u),0,TAU,64,Color.WHITE,2.,true)
		flask(self,origin.lerp(end,u)+Vector2.UP*460*u*(1.-u),color,TAU*u)
	else:
		for i in 20:
			var u := fmod(age*1.3+i*.61,1.)
			var p := Vector2.from_angle(i*2.4)*RADIUS*.84*sqrt(i/20.)-Vector2.DOWN*u*22.
			draw_circle(p,6.+u*8,Color(color.lightened(.5),alpha*(1.-u)),false,2.,true)
