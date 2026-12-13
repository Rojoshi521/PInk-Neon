extends Label
## Shows the controls and some live info on screen while testing.

var player: Node


func _process(_delta: float) -> void:
	if player == null:
		player = get_tree().get_first_node_in_group("player")
		if player == null:
			return
	var dash_text := "READY" if player.dash_cooldown_timer == 0.0 else "%.1fs" % player.dash_cooldown_timer
	var weapon_text: String = player.weapon_stats[player.weapon()].label if player.weapon() != "" else "NONE"
	text = "WASD move   Space dash / hold to sprint   Ctrl vault   Alt crouch   Wheel weapon   Click shoot   Right click aim   R reload   1–4 augments   E open   Q equipment   G overdrive   Tab loadout   H synergies\n" \
		+ "State: %s    Weapon: %s    Facing: %s    Speed: %d    Dash: %s    Aiming: %s    Spread: %.1f°" % [
			player.state.to_upper(), weapon_text, player.facing.to_upper(), player.velocity.length(), dash_text,
			"YES" if player.aiming_down else "no", player.current_spread]
