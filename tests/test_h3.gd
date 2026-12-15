extends "res://tests/henchman_checks.gd"


class Target extends Node2D:
	var dead := false
	var height := 0.0


func _initialize() -> void:
	_check_guard("h3", "aim_sniper", "throw")


func _check_special(guard: Node) -> void:
	# A cell can be unloaded on the same frame the guard was added.
	var transient := (load(guard.scene_file_path) as PackedScene).instantiate()
	root.add_child(transient)
	var sight: Node = transient.get("_laser")
	transient.set("drop_chance", 1.0)
	transient.call("_go_down")
	transient.free()
	_check(not is_instance_valid(sight), "Detached effect after unloading the guard")
	var player := Target.new()
	root.add_child(player)
	guard.player = player
	guard.velocity = Vector2.ZERO
	guard.height = 37.0
	var sprite: AnimatedSprite2D = guard.sprite
	var frames := sprite.sprite_frames
	for i in DIRS.size():
		var dir: String = DIRS[i]
		player.position = guard.position + Vector2.DOWN.rotated(-i * PI/4.0) * 340.0
		guard.facing = dir
		guard._start_move("snipe")
		var aim := "aim_sniper_" + dir
		for frame in [0, 6]:
			# Sample the first pose before the animation has caught up with the turn.
			if frame > 0:
				guard._update_animation(0.0)
				sprite.frame = frame
			var tip: Vector2 = frames.get_frame_texture(aim, frame).get_meta("effect_origin")
			var start: Vector2 = guard.global_position + tip * sprite.scale - Vector2(0, guard.height)
			_check(guard.muzzle_world().is_equal_approx(start), "Misaligned aim effect " + dir)
		guard._start_move("throw")
		var length: float = guard._move_len
		_check(is_equal_approx(length, 24.0 / 14.0), "Throw duration changed " + dir)
		guard._do_move(length * 0.4)
		guard.shake_timer = 0.04
		guard._update_animation(0.05)
		_check(sprite.animation == "hurt_" + dir, "No throw flinch " + dir)
		guard._do_move(length * 0.315)
		guard._update_animation(0.0)
		var count := frames.get_frame_count("throw_"+dir)
		var held := floori(count*guard.grenade_release)
		_check(count==144 and sprite.animation == "throw_" + dir and sprite.frame == floori(count*.715), "Throw restarted " + dir)
		guard._do_move(length * .004)
		guard._update_animation(0.)
		_check(sprite.frame==held, "Last held pose missing " + dir)
		_check(not guard._fired and get_nodes_in_group("enemy_grenade").is_empty(), "Early release " + dir)
		var hand: Vector2 = frames.get_frame_texture("throw_" + dir, held).get_meta("effect_origin")
		guard._do_move(length * 0.006)
		guard._update_animation(0.0)
		_check(sprite.frame == held+1, "Still holding after release " + dir)
		guard._do_move(length * 0.28)
		var effects := get_nodes_in_group("enemy_grenade")
		_check(effects.size() == 1 and guard._move == "", "Bad throw count or recovery " + dir)
		for ball in effects:
			var start: Vector2 = guard.global_position + hand * sprite.scale - Vector2(0, guard.height)
			_check((ball.from - Vector2(0,ball.from_height)).is_equal_approx(start), "Detached throw " + dir)
			ball.free()
	guard.height = 0.0
	guard.player = null
	player.free()
