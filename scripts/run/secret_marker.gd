extends Area2D
## Non-blocking world clue. Only a sealed cracked panel receives player shots.
const ENTRANCES = preload("res://art/terrain/secret_entrances.svg")
const IDS := ["den","arcade","clinic","server","armory","market","roof","cache"]
const FRAME := Vector2(512,640)
var player: Node2D
var room: Dictionary
var role := "door"
var lift := 0.
var clock := 0.
var seen := false
var taken := false
var tint: Color
var prop: Sprite2D


static func _frame(id: String, lit: bool) -> Rect2:
	var index := IDS.find(id)
	return Rect2(Vector2(index%4,(index>>2) + (2 if lit else 0))*FRAME,FRAME)


static func entrance(id: String, unlocked: bool, width: float) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.texture = ENTRANCES
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	sprite.region_enabled = true
	sprite.region_filter_clip_enabled = true
	sprite.region_rect = _frame(id,unlocked)
	sprite.scale = Vector2.ONE*width/FRAME.x
	return sprite

func _ready():
	collision_layer = 0
	collision_mask = 0
	monitoring = false
	z_index = 3
	tint = room.data[1]
	if role=="door" and room.id=="den":
		collision_layer = 1<<10
		var shape := CollisionShape2D.new()
		shape.shape = RectangleShape2D.new()
		shape.shape.size = Vector2(145,62)
		add_child(shape)
	if role=="door" and not room.has("district"):
		player = get_tree().get_first_node_in_group("player")
		prop = entrance(room.id,room.open,200)
		# The center of the projecting base is at y=252 in the 2x sheet.
		prop.offset.y = FRAME.y*.5-252*2
		prop.position.y = -lift
		add_child(prop)


func hit(damage: float, at: Vector2, _direction: Vector2, info: Dictionary):
	if damage>0 and info.get("player",false) and absf(global_position.y-at.y-lift-100)<115:
		crack()


func crack():
	if room.id=="den" and not room.open:
		room.open = true
		seen = true
		set_deferred("collision_layer",0)
		MenuAudio.play("vault")
		queue_redraw()


func _process(delta):
	if taken or room.spent:
		hide()
		set_process(false)
		return
	clock += delta
	if prop and prop.texture==ENTRANCES:
		var lit: bool = room.open and (room.id!="clinic" or sin(clock*4)>-.5)
		prop.region_rect = _frame(room.id,lit)
		var alpha := 1.
		if room.id=="arcade" and (fmod(clock,2.)<.18 or absf(fmod(clock,2.)-.98)<.04):
			alpha = .38
		prop.modulate.a = alpha*proximity_alpha()
	queue_redraw()


func proximity_alpha() -> float:
	if not is_instance_valid(player):
		return 1.
	var distance := ((player.global_position-global_position)*Vector2(1,1.5)).length()
	return lerpf(.45,1.,smoothstep(42.,116.,distance))


func _draw():
	var ink := Color("100d22")
	var glow := .6+.4*sin(clock*4)
	draw_set_transform(Vector2.UP*lift)
	if role!="door":
		var tile := Rect2(-25,-48+glow*9,50,32)
		draw_rect(tile,ink)
		draw_rect(tile,tint,false,3)
		draw_rect(Rect2(tile.position+Vector2(4,6),Vector2(42,6)),tint)
		for i in (3 if role=="code" else 1):
			draw_rect(Rect2(tile.position+Vector2(6+i*12,18),Vector2(7,8)),Color.WHITE)
		return
	var radius := 104.+glow*6.
	var outline := PackedVector2Array([Vector2(-1,0),Vector2(0,-.5),Vector2(1,0),Vector2(0,.5),Vector2(-1,0)])
	for i in outline.size():
		outline[i] *= radius
	draw_colored_polygon(outline,Color(ink,.7))
	if room.open:
		draw_polyline(outline,Color(tint,.23+glow*.45),3,true)
	if room.id=="clinic":
		for i in 3:
			var tail := Vector2(45+i*28,34+i*14)
			draw_polyline([tail+Vector2(3,11),tail,tail+Vector2(15,-1)],Color(tint,.55+.45*sin(clock*4+i)),5,true)
