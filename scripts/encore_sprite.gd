extends "res://scripts/neon_boss_rig.gd"
## Each rig supplies a texture, foot pivot and action-specific joint rotations.
var skin: MeshInstance2D
var ink: ShaderMaterial
var anchor: Vector2
var ratio: float
var mirror := 1.
var shadow_width: float
var overlay: Node2D

func bind_skin(id:int, art:Texture2D, pivot:Vector2, scale_factor:float, width:float) -> void:
	if skin: return
	skin = MeshInstance2D.new()
	ink = ShaderMaterial.new()
	overlay = Node2D.new()
	anchor = pivot
	ratio = scale_factor
	shadow_width = width
	var grid := PlaneMesh.new()
	grid.orientation = PlaneMesh.FACE_Z
	grid.size = art.get_size()
	grid.subdivide_width = 71
	grid.subdivide_depth = 71
	skin.mesh = grid
	skin.texture = art
	skin.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	ink.shader = preload("res://scripts/encore_skin.gdshader")
	ink.set_shader_parameter("id",id)
	ink.set_shader_parameter("art_size",art.get_size())
	skin.material = ink
	add_child(skin)
	add_child(overlay)
	overlay.draw.connect(_extras)
	_process(0.)

func _extras() -> void:
	pass

func _draw() -> void:
	oval(Vector2.ZERO,shadow_width,shadow_width*.17,Color(0.04,.01,.09,.53))

func _process(dt:float) -> void:
	super._process(dt)
	if not skin: return
	if facing.contains("w"): mirror = -1.
	elif facing.contains("e"): mirror = 1.
	var walk := action=="walk"
	var bounce := -absf(sin(clock*11.))*6. if walk else 0.
	var flash := 0.
	if material is ShaderMaterial:
		flash = float(material.get_shader_parameter("flash_amount"))
	ink.set_shader_parameter("flash",flash)
	ink.set_shader_parameter("clock",clock)
	ink.set_shader_parameter("walk",1. if walk else 0.)
	ink.set_shader_parameter("hide_body",hidden_depth)
	ink.set_shader_parameter("beat",pulse(.48))
	ink.set_shader_parameter("accent",tint)
	var pose := Transform2D(.014*sin(clock*3.)+.12*fall,Vector2(1.,1.-.66*fall),0.,Vector2(0,bounce))
	if action=="stun": pose.origin.x = sin(clock*44.)*4.
	pose = _pose(pose,pulse(.48))
	pose = pose.scaled_local(Vector2(mirror,1.)*ratio)
	skin.transform = pose.translated_local(skin.texture.get_size()*.5-anchor)
	overlay.transform = pose.translated_local(-anchor)
	overlay.queue_redraw()

func _pose(pose:Transform2D,_power:float) -> Transform2D:
	return pose
