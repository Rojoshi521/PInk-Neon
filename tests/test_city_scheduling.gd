extends SceneTree
## Probe evenly phased moving targets and exact contact checks independent of view.
const Graphics = preload("res://scripts/graphics.gd")
var failures := 0

class Actor extends Node2D:
	var dead := false
	var immune := false
	var height := 0.
	var hits := []

	func light_hit(hue, _lamp):
		hits.append(hue)

	func light_immune():
		return immune

class Fixture extends "res://scripts/lamp_colors.gd":
	var queries := 0

	func _ready():
		add_to_group("light_fixture")
		colour = "red"
		set_process(false)

	func is_lit() -> bool:
		return not destroyed

	func contact_bounds() -> Rect2:
		return Rect2(global_position-Vector2(70,55),Vector2(140,110))

	func covers(point: Vector2, height := 0.) -> bool:
		queries += 1
		return absf(height-mount_lift)<26. and contact_bounds().has_point(point)


func _initialize():
	call_deferred("_run")


func check(ok: bool, note: String):
	if not ok:
		push_error(note)
		failures += 1


func _run():
	var patrol = load("res://scripts/run/city_patrol.gd")
	var routes := []
	var hits := {}
	for i in 16:
		routes.append(patrol.new([],i))
	for frame in 8:
		await physics_frame
		var scheduled := 0
		for route in routes:
			if route.retarget(Vector2.ZERO,Vector2(15,10),Vector2(1700,0)):
				scheduled += 1
				hits[route.slot] = true
			check(route.retarget(Vector2.ZERO,Vector2(800,0),Vector2(1700,0)),"Large move waited")
		check(scheduled==2,"Long chases refreshed together")
	check(hits.size()==16,"Starved chase")
	var scene := Node2D.new()
	root.add_child(scene)
	current_scene = scene
	var light = load("res://scripts/light_effects.gd").new()
	scene.add_child(light)
	light.set_physics_process(false)
	var rider := Actor.new()
	rider.add_to_group("player")
	scene.add_child(rider)
	var remote := Actor.new()
	remote.add_to_group("npc")
	remote.position = Vector2(-9000,4250)
	scene.add_child(remote)
	var fixtures := []
	for i in 110:
		var fixture := Fixture.new()
		var sprite := Sprite2D.new()
		sprite.name = "Sprite"
		fixture.add_child(sprite)
		fixture.position = Vector2(i*500,0)
		scene.add_child(fixture)
		fixtures.append(fixture)
	fixtures[1].position = remote.position
	rider.immune = true
	light._physics_process(.05)
	check(rider.hits.is_empty() and remote.hits==["red"],"Travel protection or distant enemy")
	rider.immune = false
	light._physics_process(.05)
	check(rider.hits==["red"] and remote.hits.size()==1,"Repeat timer or landing")
	check(fixtures.all(func(f):return f==fixtures[0] or f==fixtures[1] or f.queries==0),"Tested remote fixtures")
	for level in 3:
		Graphics.lighting = level
		fixtures[0].colour = ["blue","green","pink"][level]
		light._physics_process(.05)
		check(rider.hits.back()==fixtures[0].colour,"Missed immediate color change")
	rider.height = 54.
	fixtures[0].colour = "orange"
	light._physics_process(3.1)
	check(rider.hits.size()==4 and remote.hits.size()==2,"Height filter or repeat timer")
	fixtures[0].mount_lift = 54.
	fixtures[0].position = Vector2(2000,0)
	fixtures[4].destroyed = true
	rider.position = fixtures[0].position
	light._physics_process(.05)
	check(rider.hits.back()=="orange","Moving fixture or elevation")
	scene.queue_free()
	await process_frame
	print("Scheduled chases and light contact failures ",failures)
	quit(int(failures>0))
