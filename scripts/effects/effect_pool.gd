extends Node2D
## Idle effects live outside the tree, with no processing, groups or drawing.
## Keep a bounded reserve for each script, owned by the current scene only.
const Graphics = preload("res://scripts/graphics.gd")
const LIMIT := 128
static var _additive: CanvasItemMaterial
static var _unshaded: CanvasItemMaterial

class Reserve:
	var bins := {}
	var created := 0
	var reused := 0
	var closed := false

	func close():
		closed = true
		for bin in bins.values():
			for item in bin:
				item.free()
		bins.clear()


var _reserve: Reserve


static func take(kind: Script) -> Node2D:
	var scene := (Engine.get_main_loop() as SceneTree).current_scene
	if not scene or not scene.is_inside_tree():
		return kind.new()
	var store: Reserve
	if scene.has_meta(&"effect_reserve"):
		store = scene.get_meta(&"effect_reserve")
	if not store or store.closed:
		store = Reserve.new()
		scene.set_meta(&"effect_reserve",store)
		scene.tree_exiting.connect(store.close,CONNECT_ONE_SHOT)
	var bin: Array = store.bins.get_or_add(kind,[])
	var effect
	if bin.is_empty():
		effect = kind.new()
		store.created += 1
	else:
		effect = bin.pop_back()
		store.reused += 1
	effect._reserve = store
	return effect


static func shared_material(unshaded := false) -> CanvasItemMaterial:
	if unshaded:
		if not _unshaded:
			_unshaded = CanvasItemMaterial.new()
			_unshaded.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
		return _unshaded
	if not _additive:
		_additive = CanvasItemMaterial.new()
		_additive.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	return _additive


func _retire():
	if not _reserve or _reserve.closed or is_queued_for_deletion():
		queue_free()
		return
	var bin: Array = _reserve.bins[get_script()]
	if bin.size() >= LIMIT:
		queue_free()
		return
	for group in get_groups():
		remove_from_group(group)
	get_parent().remove_child(self)
	_reserve = null
	transform = Transform2D.IDENTITY
	modulate = Color.WHITE
	_reset_effect()
	request_ready()
	bin.append(self)


func _reset_effect():
	pass
