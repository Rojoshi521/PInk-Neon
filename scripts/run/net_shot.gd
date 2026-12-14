extends "res://scripts/effects/bullet.gd"
## Echo projectiles stay on the hostile collision path, including during a player dodge.
var echo
var ricochet_left := false

func _draw():
	if info.get("crescent",false):
		draw_arc(Vector2(-68,0),78.,-1.15,1.15,20,color,12.)
		draw_arc(Vector2(-68,0),78.,-.8,.8,16,Color.WHITE,4.)
	else: super._draw()

func _impact(target: Object, at: Vector2, lift: float):
	if is_instance_valid(echo) and not echo.dead and is_instance_valid(target) and target==echo.player and target.get("shield")!=null:
		var hp: float = target.health
		var before: float = target.health+target.shield
		super._impact(target,at,lift)
		if target.health+target.shield<before:
			echo.build.dealt(maxf(0.,hp-target.health),info.get("ability",false))
			echo.connected(target,info,damage)
	else:
		super._impact(target,at,lift)

func _bounce_wall(normal: Vector2, distance: float, lift: float) -> bool:
	if not ricochet_left or normal.is_zero_approx(): return false
	ricochet_left = false
	direction = direction.bounce(normal)
	damage *= .8 if is_instance_valid(echo) and echo.build.skill("bank_shot") else .5
	rotation = direction.angle()
	height = lift
	_traveled += distance+3
	global_position += normal*3
	return true

