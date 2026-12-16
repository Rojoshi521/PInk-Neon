extends Node2D
## Position is the landing point on the floor. Origin is relative to it in screen space.
const ISO := Vector2(1,.5)
const LIFE := 4.
var origin := Vector2.ZERO
var lift := 0.
var radius := 95.
var flight := .78 / Run.Pace.PROJECTILE
var damage := 14.
var tint := Color.GREEN
var age := 0.
var next_tick := .5


func _ready() -> void:
	z_index = 3
	add_to_group("chemist_glob")


func _physics_process(delta: float) -> void:
	var airborne := age < flight
	age += delta * (Run.enemy_time if airborne else 1.)
	var wet := age-flight
	if wet >= LIFE:
		queue_free()
		return
	if wet >= 0:
		if airborne:
			z_index = 1 if lift > 0 else -1
			_damage(damage)
		elif wet >= next_tick:
			next_tick += .5
			_damage(3.)
	queue_redraw()


func _damage(amount: float) -> void:
	var hero = get_tree().get_first_node_in_group("player")
	if not hero or hero.dead or absf(hero.height-lift) >= 40.:
		return
	if ((hero.global_position-global_position)/ISO).length() <= radius:
		hero.hit(amount*Run.enemy_damage_mult(),hero.global_position-Vector2(0,hero.height+60),
			Vector2.ZERO,{"kind":"explosive","source_name":"The Chemist"})


func _draw() -> void:
	var end := Vector2.UP*lift
	var wet := age-flight
	var alpha := clampf((LIFE-wet)*2,0.,1.)
	draw_set_transform(end,0,ISO)
	draw_circle(Vector2.ZERO,radius,Color(tint,.12 if wet < 0 else .35*alpha))
	draw_arc(Vector2.ZERO,radius,0,TAU,40,Color(tint,alpha),2.,true)
	if wet < 0:
		draw_arc(Vector2.ZERO,maxf(1.,-wet/flight*radius),0,TAU,40,Color.WHITE,1.3,true)
	else:
		for i in 14:
			var offset := Vector2.from_angle(i*2.4)*radius*sqrt(i/14.)*.76
			draw_circle(offset,16+3*sin(age*6+i),Color(tint,.35*alpha))
	draw_set_transform(Vector2.ZERO,0,Vector2.ONE)
	if wet < 0:
		for i in range(4,-1,-1):
			var u := maxf(0.,age/flight-i*.035)
			var p := origin.lerp(end,u)+Vector2.UP*520*u*(1-u)
			draw_circle(p,18-i*3,Color(tint,1.-i*.17))
			draw_circle(p-Vector2(4,5),maxf(1,5-i),Color.WHITE)
	else:
		for i in 14:
			var u := fmod(wet*1.8+.618*i,1.)
			var p := end+Vector2.from_angle(i*2.4)*ISO*radius*.72*sin(i*7.)-Vector2.DOWN*u*23
			draw_circle(p,3+u*5,Color(tint.lightened(.55),(1-u)*alpha),false,1.8,true)
