extends "res://tests/henchman_checks.gd"


class Target extends Node2D:
	var dead := false
	var height := 0.0


func _initialize() -> void:
	_check_guard("h4", "aim_launcher", "roll")


func _check_special(guard: Node) -> void:
	var player := Target.new()
	root.add_child(player)
	guard.player = player
	guard.height = 37.0
	guard.velocity = Vector2.ZERO
	var original_angle: float = guard.roll_angle
	guard.roll_angle = 0.0
	var sprite: AnimatedSprite2D = guard.sprite
	var frames := sprite.sprite_frames
	for i in DIRS.size():
		var dir: String = DIRS[i]
		player.position = guard.position + Vector2.DOWN.rotated(-i * PI/4.0) * 340.0
		guard._start_roll(player.position - guard.position)
		var length: float = guard._move_len
		_check(is_equal_approx(length, 20.0 / 22.0), "Roll duration changed " + dir)
		# Sample the travel window without moving the test actor outside a physics tick.
		guard._move_t = length * 0.49
		guard.shake_timer = 0.03
		guard._update_animation(0.05)
		var count := frames.get_frame_count("roll_"+dir)
		_check(count>=60 and sprite.animation == "roll_" + dir and sprite.frame == floori(.49*count), "Flinch broke roll " + dir)
		guard._move_t = length * 0.84
		guard._update_animation(0.0)
		_check(sprite.frame == floori(.84*count) and sprite.speed_scale == 0.0, "Roll out of sync " + dir)
		guard._do_move(length * 0.17)
		_check(guard._move == "aim" and is_equal_approx(guard._aim_t, 0.08), "Bad recovery " + dir)
		var aim := "aim_launcher_" + dir
		var tip: Vector2 = frames.get_frame_texture(aim, 0).get_meta("effect_origin") * sprite.scale
		_check(guard._muzzle_offset().is_equal_approx(tip), "Misaligned effect after turn " + dir)
		guard._update_animation(0.0)
		_check(sprite.animation == aim and sprite.speed_scale > 0, "Aim did not resume " + dir)
		guard._do_move(0.09)
		guard._do_move(0.4)
		var effects := get_nodes_in_group("enemy_grenade")
		_check(effects.size() == 1 and guard._move == "", "Bad shot count or recovery " + dir)
		for ball in effects:
			var start: Vector2 = guard.global_position + tip - Vector2(0, guard.height)
			_check((ball.from - Vector2(0, ball.from_height)).is_equal_approx(start), "Detached effect " + dir)
			ball.free()
		guard.recoil_offset = Vector2.ZERO
	guard.roll_angle = original_angle
	guard.height = 0.0
	guard.player = null
	player.free()
