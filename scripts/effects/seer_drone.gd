extends Area2D

const ART = preload("res://art/blind_seer/blind_seer_rig.png")
const LAYER := 1 << 10
var orange := false
var health := 40.
var rebuild := 0.
var flash := 0.
var lift := 120.
var tint := Color("43ecff")
var flank := 0.


func _ready():
	add_to_group("seer_drone")
	if orange:
		tint = Color("ff9026")
	z_index = 2
	collision_layer = LAYER
	collision_mask = 0
	monitoring = false
	var shape := CollisionShape2D.new()
	shape.shape = CircleShape2D.new()
	shape.shape.radius = 40.
	shape.scale.y = .55
	add_child(shape)


func hit(damage: float, _point: Vector2, _dir: Vector2, info := {}):
	if health <= 0 or not info.get("player",false):
		return
	Run.record_damage(minf(health,damage),info)
	health = maxf(0.,health-damage)
	flash = .2
	if health == 0:
		rebuild = 8.
		set_deferred("collision_layer",0)
		get_parent().lost_drone()


func restore():
	health = 40.
	rebuild = 0.
	flash = .4
	set_deferred("collision_layer",LAYER)


func advance(delta: float):
	flash = maxf(0.,flash-delta)
	if health <= 0.:
		rebuild -= delta
		if rebuild <= 0.:
			restore()


func orbit(actor, t: float, delta: float):
	if health > 0:
		var s := 1. if orange else -1.
		flank = move_toward(flank,float(actor.action == "predict"),delta*3.)
		var offset := Vector2(s*(68+11*sin(t*1.7)),sin(t*1.7+PI*.5)*13.-13.)
		var base: float = actor.height
		if flank > 0 and is_instance_valid(actor.player):
			offset = offset.lerp(actor.player.global_position-actor.global_position+Vector2(s*102,0),flank)
			base = lerpf(base,actor.player.height,flank)
		position = offset
		lift = base+120+s*10*sin(t*3.)+flank*48+actor.sprite.rise*24
		z_index = -1 if offset.y < -12 and flank == 0 else 2
	queue_redraw()


func _draw():
	var p := Vector2.UP*lift
	if health <= 0:
		var f := (8.-rebuild)*2.
		if f >= 1.:
			return
		for i in 9:
			draw_circle(p+Vector2.from_angle(i*TAU/9)*f*37+Vector2.DOWN*f*f*100,5*(1-f),tint)
		return
	var region := Rect2(1372 if orange else 1204,405,145,155)
	draw_circle(p,20+flash*32,Color(tint,.1+flash))
	draw_texture_rect_region(ART,Rect2(p-Vector2(20,21),Vector2(40,42)),region)
	if flash > 0:
		draw_circle(p+Vector2(0,4),flash*26,Color.WHITE)
	if health < 40.:
		draw_rect(Rect2(p+Vector2(-16,-26),Vector2(32,4)),Color.BLACK)
		draw_rect(Rect2(p+Vector2(-15,-25),Vector2(.75*health,2)),tint)
