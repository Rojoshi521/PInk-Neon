extends Node2D
## A locked, expanding wavefront or the radial Encore cue.
const PINK := Color("ff2a92")
const GOLD := Color("ffda68")
const REACH := 620.0
const SPEED := 740.0

var source: Node
var target: Node2D
var lift := 0.0
var target_lift := 0.0
var target_distance := 1.0
var mic := Vector2.ZERO
var radius := 0.0
var damage := 0.0
var axis := Vector2.RIGHT
var distance := 0.0
var elapsed := 0.0
var connected := false


func _ready() -> void:
	z_index = 12 if radius == 0 else 0


func _physics_process(delta: float) -> void:
	elapsed += delta*Run.enemy_time
	if radius > 0:
		if elapsed >= .82:
			queue_free()
	else:
		var previous := distance
		distance = minf(REACH,distance+delta*Run.enemy_time*SPEED*Run.Pace.PROJECTILE)
		if not connected and is_instance_valid(target) and target.get("dead") != true:
			var offset := target.global_position-global_position
			var along := offset.dot(axis)
			if along >= previous-24 and along <= distance+24 and absf(offset.cross(axis)) <= _width(distance):
				connected = true
				var attacker = source if is_instance_valid(source) else null
				var ray := PhysicsRayQueryParameters2D.create(global_position,target.global_position,1)
				var exclude: Array[RID] = []
				for n in get_tree().get_nodes_in_group("npc"):
					exclude.append(n.get_rid())
				ray.exclude = exclude
				var hit := get_world_2d().direct_space_state.intersect_ray(ray)
				var h := float(target.get("height")) if target.get("height") != null else 0.0
				if (hit.is_empty() or hit.collider == target) and absf(h-_height_at(along)) < 44:
					target.hit(damage*Run.enemy_damage_mult(),target.global_position-Vector2(0,100+h),
						axis,{"kind":"explosive","attacker":attacker,"source_name":"Celebrity"})
		if distance >= REACH:
			queue_free()
	queue_redraw()


func _height_at(d: float) -> float:
	return lerpf(lift,target_lift,clampf(d/target_distance,0,1))


func _width(d: float) -> float:
	return 23+d*.145


func _draw() -> void:
	if radius > 0:
		draw_set_transform(Vector2(0,-lift),0,Vector2(1,.5))
		for j in 3:
			var k := clampf((elapsed-j*.1)/.62,0,1)
			if k <= 0 or k >= 1:
				continue
			var r := radius*(1-pow(1-k,2))
			draw_arc(Vector2.ZERO,r,0,TAU,96,Color(GOLD if j != 1 else PINK,1-k),6,true)
			for i in 16:
				var pt := Vector2.from_angle(i*TAU/16+k*.4)*r
				draw_circle(pt,6,Color(Color.WHITE,1-k))
		return
	var shift := mic.lerp(Vector2(0,-104),smoothstep(0,270,distance))
	var fade := 1-smoothstep(530,REACH,distance)
	for i in 3:
		var d := distance-i*24
		if d < 0:
			continue
		var center := shift+axis*d-Vector2.DOWN*_height_at(d)
		var w := _width(d)*(1-i*.14)
		draw_arc(center-axis*w,w,axis.angle()-1.12,axis.angle()+1.12,32,Color(PINK,.25*fade),16,true)
		draw_arc(center-axis*w,w,axis.angle()-1.12,axis.angle()+1.12,32,Color(PINK,fade),7,true)
		draw_arc(center-axis*w,w,axis.angle()-.98,axis.angle()+.98,32,Color(Color.WHITE,fade),2,true)
