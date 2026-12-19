extends StaticBody2D
## Shared by the original barrel scene and solid workshop/city tanks.
const Burst = preload("res://scripts/effects/barrel_burst.gd")
const HEALTH := 18.
var durability := HEALTH
var kind := "drum"
var leaking := false


func _transformer():
	kind = "transformer"
	$Sprite.self_modulate = Color("77efff")
	var coil := Node2D.new()
	coil.position = Vector2(0,-get_meta("floor_lift",0.)-64.)
	coil.draw.connect(func():
		for y in [-10,0,10]:
			coil.draw_line(Vector2(-28,y),Vector2(28,y),Color("10223f"),10.)
			coil.draw_line(Vector2(-26,y),Vector2(26,y),Color("72fbff"),5.)
		coil.draw_polyline(PackedVector2Array([Vector2(6,-24),Vector2(-7,0),Vector2(7,0),Vector2(-6,24)]),Color("ffdd55"),7.))
	add_child(coil)


func _ready() -> void:
	kind = $Sprite.get_meta("model","drum")
	if has_meta("transformer"): _transformer()
	add_to_group("breakable_barrel")


func blast_hit(center: Vector2, radius: float, lift: float, amount: float, player: bool, chain := {}) -> void:
	if absf(get_meta("floor_lift",0.)-lift) > 26.:
		return
	if ((global_position-center)*Vector2(1,2)).length_squared() <= radius*radius:
		hit(amount,global_position,Vector2.ZERO,{"player":player,"blast":true,"chain":chain})


func hit(amount: float, _point: Vector2, _dir: Vector2, info := {}) -> void:
	if durability <= 0 or amount <= 0:
		return
	if info.get("player",false):
		var rider = get_tree().get_first_node_in_group("player")
		if rider and rider.get("sets") and rider.sets.pair(32): amount *= 2.
	durability -= amount
	if durability > 0:
		var street := get_tree().get_first_node_in_group("street_terrain")
		if not leaking and street and street.get_world_2d()==get_world_2d():
			leaking = true
			street.reactions.leak(global_position,get_meta("floor_lift",0.),kind,info.get("player",false))
		$Sprite.self_modulate = Color(2.6,1.8,1.5)
		create_tween().tween_property($Sprite,"self_modulate",Color("ffac98"),.12)
		return
	# A barrel can be caught in several overlapping blasts on the same tick.
	# Latch before chaining and leave physics changes until after the query.
	remove_from_group("breakable_barrel")
	$Sprite.self_modulate = Color(3.,2.,1.4)
	var player: bool = info.get("player",false)
	if player: Run.mastery.session.terrain()
	var chain: Dictionary = info.get("chain",{})
	if info.get("blast",false):
		get_tree().create_timer(.09,false).timeout.connect(_burst.bind(player,chain))
	else:
		_burst.call_deferred(player,chain)


func _burst(player: bool,chain: Dictionary) -> void:
	if not is_inside_tree() or is_queued_for_deletion():
		return
	var lift: float = get_meta("floor_lift",0.)
	var fx := Burst.new()
	fx.kind = kind
	fx.lift = lift
	fx.player_credit = player
	fx.chain = chain
	fx.position = position - Vector2.DOWN*lift
	get_parent().add_child(fx)
	var city = get_tree().get_first_node_in_group("city_life")
	if city:
		city.debris(global_position,lift)
		city.director.routes.refresh_navigation(self)
	queue_free()
