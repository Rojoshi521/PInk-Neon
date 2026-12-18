extends "res://scripts/effects/decoy.gd"
## Afterimage augment: a hologram of the player that draws enemy fire, then explodes after a few
## seconds.

const Explosion = preload("res://scripts/effects/explosion.gd")

var damage := 60.0
var radius := 180.0


func _ready() -> void:
	explosive = true
	life = 4.0
	super._ready()


func _end() -> void:
	if not dead:
		Explosion.blast(get_parent(), global_position, radius, damage, Color(1.0, 0.6, 0.2),
			{"player": true, "ability": true, "kind": "ability", "source": "afterimage_aug", "stagger": 0.5, "knockback": 300.0})
	super._end()
