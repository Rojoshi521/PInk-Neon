extends "res://scripts/elite_rig.gd"
var muzzle := Vector2.ZERO
var kick := 0.0
var rise := 0.0
var turn := 0.0
var mount := Vector2.ZERO


func _init() -> void:
	sheet = preload("res://art/mercenary/mercenary.png")


func pose(actor: Node, delta: float) -> void:
	_orient(actor)
	clock += delta
	kick = maxf(0,kick-delta*7)
	rise = maxf(0,rise-delta*4) if actor.dead else smoothstep(0,1,actor.boot)
	turn = forward.y*.49
	mount = Vector2(0,-19-46*rise)
	muzzle = (mount+Vector2(50-6*kick,0).rotated(turn))*Vector2(mirror,1)
	pose_blend.record(self,POSE_TRACKS,actor.facing)


const POSE_TRACKS := [&"clock",&"stride",&"gait",&"muzzle",&"kick",&"rise",&"turn",&"mount"]

func _draw_pose() -> void:
	draw_rect(Rect2(-10,mount.y,20,-mount.y*.55),Color('311f23'))
	_part(Rect2(1122,817,382,175),Vector2(194,169),Vector2.ZERO,0,Vector2(.18+.085*rise,.09+.175*rise))
	_part(Rect2(1182,614,329,203),Vector2(134,128),mount-Vector2(6*kick,0).rotated(turn),
		turn,Vector2(.265,.265)*(.54+.46*rise))
	draw_circle(mount*Vector2(mirror,1),4+sin(clock*6),Color("ffac24"))
