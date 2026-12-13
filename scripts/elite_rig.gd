extends AnimatedSprite2D
## Project articulated atlas parts around joints in game pixels.
# Shared joint heights for the human rigs, measured from the player idle poses.
const HIP_HEIGHT := 63.0
const TORSO_LENGTH := 43.0

const VIEWS := {"s":0,"se":1,"e":2,"ne":3,"n":4,"nw":3,"w":2,"sw":1}
var sheet: Texture2D
var clock := 0.0
var stride := 0.0
var gait := 0.0
var view := 0
var mirror := 1.0
var forward := Vector2.DOWN
var side := Vector2.RIGHT


func _orient(actor: Node) -> void:
	view = VIEWS[actor.facing]
	mirror = -1.0 if actor.facing.contains("w") else 1.0
	var angle := view * PI / 4.0
	forward = Vector2(sin(angle),cos(angle))
	side = Vector2(cos(angle),-sin(angle))


func _project(offset: Vector2) -> Vector2:
	return offset * Vector2(1,.48)


func _part(region: Rect2, pivot: Vector2, at: Vector2, angle: float, ratio: Vector2, tint := Color.WHITE) -> void:
	draw_set_transform(at * Vector2(mirror,1),angle * mirror,ratio * Vector2(mirror,1))
	draw_texture_rect_region(sheet,Rect2(-pivot,region.size),region,tint)
	draw_set_transform(Vector2.ZERO,0,Vector2.ONE)


func _bone(region: Rect2, start: Vector2, end: Vector2, a: Vector2, b: Vector2, width: float, tint: Color) -> void:
	var axis := end-start
	var scale_y := sqrt(maxf(0.01,a.distance_squared_to(b) - pow(axis.x*width,2))) / axis.y
	var rotation_angle := (b-a).angle() - (axis*Vector2(width,scale_y)).angle()
	_part(region,start,a,rotation_angle,Vector2(width,scale_y),tint)
