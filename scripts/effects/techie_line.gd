extends Node2D
const CYAN := Color("32fcfa")
const ISO := Vector2(1,.5)
const RADIUS := 82.0
const WARNING := .75
const STEP := .095
var source: Node
var damage: float
var centers := PackedVector2Array()
var lift := 0.0
var elapsed := 0.0
var fired := 0
var connected := false


func setup(origin: Vector2, target: Vector2, height: float) -> void:
	lift = height
	var axis := (target-origin)/ISO
	var dir := axis.normalized() if axis.length() > 0 else Vector2.RIGHT
	var count := maxi(1,floori(axis.length()/104))
	for i in range(1,count+3):
		centers.append(target+dir*ISO*(i-count)*104)


func _ready() -> void:
	global_position = Vector2.ZERO


func _process(delta: float) -> void:
	elapsed += delta*Run.enemy_time
	while fired < centers.size() and elapsed >= WARNING+STEP*fired:
		if not connected:
			_pulse(centers[fired])
		fired += 1
	if elapsed > WARNING+STEP*centers.size()+.4:
		queue_free()
	queue_redraw()


func _pulse(center: Vector2) -> void:
	var p = get_tree().get_first_node_in_group("player")
	if not p or p.dead or absf(p.height-lift) >= 40 or ((p.global_position-center)/ISO).length() > RADIUS:
		return
	connected = true
	var attacker = source if is_instance_valid(source) else null
	if p.invulnerable > 0 or p._dome_protects(attacker):
		return
	p.hit(damage*Run.enemy_damage_mult(),p.global_position-Vector2(0,100+p.height),
		(centers[1]-centers[0]).normalized(),{"kind":"explosive","source_name":"Techie","attacker":attacker})
	if not p.dead:
		p._start_debuff("techie_slow",3.0,.4)


func _draw() -> void:
	for i in centers.size():
		var age := elapsed-WARNING-STEP*i
		if age >= .4:
			continue
		var fade := 1-clampf(age/.4,0,1)
		draw_set_transform(centers[i]-Vector2.DOWN*lift,0,ISO)
		draw_circle(Vector2.ZERO,RADIUS,Color(CYAN,(.13 if age < 0 else .55)*fade))
		draw_arc(Vector2.ZERO,RADIUS,0,TAU,48,Color("12122b",fade),6,true)
		draw_arc(Vector2.ZERO,RADIUS,0,TAU,48,Color(CYAN,fade),3,true)
		if age < 0:
			draw_arc(Vector2.ZERO,RADIUS,-PI/2,-PI/2+TAU*elapsed/(WARNING+STEP*i),48,Color.WHITE,3,true)
		else:
			for j in 10:
				var pt := Vector2.from_angle(TAU*j/10)*RADIUS*(1-.6*fade)
				draw_line(pt,pt-Vector2.DOWN*141*fade,Color(CYAN,fade),5,true)
				draw_circle(pt-Vector2.DOWN*141*fade,4,Color(Color.WHITE,fade))
	draw_set_transform(Vector2.ZERO,0,Vector2.ONE)
