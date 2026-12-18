extends Label
## Shows the controls and some live info on screen while testing.

var player: Node
var show_stats := false


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_F3:
		show_stats = not show_stats


func _ready() -> void:
	add_theme_font_size_override("font_size", 15)
	add_theme_constant_override("line_spacing", 0)
	add_theme_constant_override("outline_size", 4)
	add_theme_color_override("font_outline_color", Color("#090618e0"))


func _process(_delta: float) -> void:
	if player == null:
		player = get_tree().get_first_node_in_group("player")
		if player == null:
			return
	if not show_stats:
		var reload_hint := "" if player.trio.specialized() else "   R reload"
		text = "WASD move   Space dash / sprint   Ctrl vault/drop   Alt crouch / slide   Wheel weapon\n" \
			+ "Click attack   Right click aim" + reload_hint + "   1–4 augments   Q equipment   E use\n" \
			+ "G ascension   Tab loadout   H synergies   F3 stats"
		if get_parent().has_node("Minimap"):
			text += "   M map   F terrain   V route   C cycle   Esc pause"
		return
	var dash_text := "READY" if player.dash_cooldown_timer == 0.0 else "%.1fs" % player.dash_cooldown_timer
	var weapon_text: String = player.weapon_stats[player.weapon()].label if player.weapon() != "" else "NONE"
	text = "F3   Controls\n" \
		+ "State: %s    Weapon: %s    Facing: %s\nSpeed: %d    Dash: %s    Aiming: %s    Spread: %.1f°" % [
			player.state.to_upper(), weapon_text, player.facing.to_upper(), player.velocity.length(), dash_text,
			"YES" if player.aiming_down else "no", player.current_spread]
