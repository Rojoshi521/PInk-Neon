extends Area2D
## A shootable link or puppet. Enemy bullets ignore the player-only drone layer.
const Art = preload("res://scripts/streets/props.gd")
var link := false
var hp := 22.
var index := 0
var sensor := CollisionShape2D.new()
var lift := 0.
var beam := Vector2.ZERO
var age := 0.


func _ready():
	collision_layer = 1<<10
	collision_mask = 0
	monitoring = false
	if link:
		sensor.shape = RectangleShape2D.new()
	else:
		sensor.shape = CircleShape2D.new()
		sensor.shape.radius = 32.
		hp = 45.
	add_child(sensor)


func hit(damage: float, _point: Vector2, _dir: Vector2, _info := {}):
	hp -= damage
	if hp<=0:
		queue_free()


func connect_to(start: Vector2, end: Vector2, height: float, dt: float):
	global_position = (start+end)*.5
	beam = end-start
	sensor.shape.size = Vector2(maxf(1.,beam.length()),24.)
	sensor.rotation = beam.angle()
	lift = height+86.
	age += dt
	queue_redraw()


func _draw():
	var ink := Color("1d1226")
	if link:
		draw_set_transform(Vector2.UP*lift,beam.angle(),Vector2.ONE)
		var v := Vector2.RIGHT*beam.length()*.5
		draw_line(-v,v,Color("2bfa9680"),13.)
		draw_line(-v,v,Color("93ffcd"),4.)
		draw_circle((-v).lerp(v,fmod(age*1.6,1.)),6.,Color.WHITE)
		draw_circle(Vector2.ZERO,19.,ink)
		draw_circle(Vector2.ZERO,16.,Color("19bd7b"))
		draw_line(Vector2(-10,0),Vector2(10,0),Color.WHITE,6.)
		draw_line(Vector2(0,-10),Vector2(0,10),Color.WHITE,6.)
		return
	Art.paint(self,Art.BLADE+index,Vector2.UP*(lift+10.),78.,sin(age*8.)*.17,index==0)
