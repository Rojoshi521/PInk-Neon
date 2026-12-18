extends StaticBody2D
## Shared by the original barrel scene and solid workshop/city tanks.
const Burst = preload("res://scripts/effects/barrel_burst.gd")
const HEALTH := 18.
var durability := HEALTH
var kind := "drum"


func _ready() -> void:
	kind = $Sprite.get_meta("model","drum")
	add_to_group("breakable_barrel")


func blast_hit(center: Vector2, radius: float, lift: float, amount: float, player: bool) -> void:
	if absf(get_meta("floor_lift",0.)-lift) > 26.:
		return
	if ((global_position-center)*Vector2(1,2)).length_squared() <= radius*radius:
		hit(amount,global_position,Vector2.ZERO,{"player":player,"blast":true})


func hit(amount: float, _point: Vector2, _dir: Vector2, info := {}) -> void:
	if durability <= 0 or amount <= 0:
		return
	durability -= amount
	if durability > 0:
		$Sprite.self_modulate = Color(2.6,1.8,1.5)
		create_tween().tween_property($Sprite,"self_modulate",Color("ffac98"),.12)
		return
	# A barrel can be caught in several overlapping blasts on the same tick.
	# Latch before chaining and leave physics changes until after the query.
	remove_from_group("breakable_barrel")
	$Sprite.self_modulate = Color(3.,2.,1.4)
	var player: bool = info.get("player",false)
	if info.get("blast",false):
		get_tree().create_timer(.09,false).timeout.connect(_burst.bind(player))
	else:
		_burst.call_deferred(player)


func _burst(player: bool) -> void:
	if not is_inside_tree() or is_queued_for_deletion():
		return
	var lift: float = get_meta("floor_lift",0.)
	var fx := Burst.new()
	fx.kind = kind
	fx.lift = lift
	fx.player_credit = player
	fx.position = position - Vector2.DOWN*lift
	get_parent().add_child(fx)
	var city = get_tree().get_first_node_in_group("city_life")
	if city:
		city.debris(global_position,lift)
		city.director.routes.refresh_navigation(self)
	queue_free()
