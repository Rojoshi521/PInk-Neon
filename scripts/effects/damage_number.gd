extends "res://scripts/effects/effect_pool.gd"
## Shared arcade numerals. Each hex row holds seven pixels, top to bottom.
## The last glyph is the narrow exclamation mark for critical hits.
const GLYPHS := [
	[0x3e,0x7f,0x63,0x63,0x63,0x63,0x63,0x7f,0x3e],
	[0x0c,0x1c,0x3c,0x0c,0x0c,0x0c,0x0c,0x3f,0x3f],
	[0x7e,0x7f,0x03,0x0f,0x3e,0x78,0x60,0x7f,0x7f],
	[0x7e,0x7f,0x03,0x1e,0x1e,0x03,0x03,0x7f,0x7e],
	[0x63,0x63,0x63,0x63,0x7f,0x3f,0x03,0x03,0x03],
	[0x7f,0x7f,0x60,0x7e,0x7f,0x03,0x03,0x7f,0x7e],
	[0x1f,0x3f,0x60,0x7e,0x7f,0x63,0x63,0x7f,0x3e],
	[0x7f,0x7f,0x03,0x06,0x0c,0x18,0x18,0x30,0x30],
	[0x3e,0x7f,0x63,0x3e,0x3e,0x63,0x63,0x7f,0x3e],
	[0x3e,0x7f,0x63,0x63,0x7f,0x3f,0x03,0x7e,0x7c],
	[0x70,0x70,0x70,0x70,0x60,0x60,0x00,0x60,0x60],
]
const CELL := Vector2(36,39)
const PINK := Color("ff389f")
static var atlas: ImageTexture
var amount := 0
var color := Color("ffd954")
var life := .8
var scale_up := 1.
var critical := false
var _age := 0.
var _drift := Vector2.ZERO
var _digits := PackedInt32Array()
var _width := 0.
var target_id := 0
var style := 0
var rider := ""
var hit_channel := ""
var _since_hit := 0.


# Bake the outlines separately so adjacent digits never cover one another.
static func _build_atlas() -> ImageTexture:
	var image := Image.create(int(CELL.x)*GLYPHS.size(),int(CELL.y)*2,false,Image.FORMAT_RGBA8)
	for i in GLYPHS.size():
		for y in 9:
			for x in 7:
				if not (GLYPHS[i][y] & (64 >> x)): continue
				var px := i*36+4+x*3+roundi((8-y)*.65)
				var py := 4+y*3
				image.fill_rect(Rect2i(px-3,py-3,9,12),Color("100b20"))
				var light := 1. if y<6 else .78
				image.fill_rect(Rect2i(px,39+py,3,3),Color(light,light,light))
	return ImageTexture.create_from_image(image)


func _reset_effect():
	amount = 0
	color = Color("ffd954")
	life = .8
	scale_up = 1.
	critical = false
	_age = 0.
	target_id = 0
	style = 0
	rider = ""
	hit_channel = ""
	_since_hit = 0.
	_digits.clear()


func _ready() -> void:
	reset_physics_interpolation()
	if atlas==null: atlas = _build_atlas()
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	z_index = 22 if critical else 21
	z_as_relative = false
	_drift = Vector2(randf_range(-30,30),-138 if critical else -90)
	_rebuild()


func combine(value: int) -> bool:
	# Limit the rolling window so a stream of bullets never creates an immortal label.
	if _since_hit>.145 or _age>.42 or not is_inside_tree() or is_queued_for_deletion(): return false
	_since_hit = 0.
	amount += value
	_rebuild()
	queue_redraw()
	return true


func _rebuild():
	_digits.clear()
	for digit in str(maxi(0,amount)):
		_digits.append(int(digit))
	_width = _digits.size()*24.-3.
	if critical:
		_digits.append(10)
		_width += 12.
		color = PINK
		scale_up = 1.42
	_update_pop()


func _process(delta: float) -> void:
	_age += delta
	_since_hit += delta
	if _age>=life:
		_retire()
		return
	position += _drift*delta
	_drift.y += 120.*delta
	modulate.a = 1.-pow(_age/life,2.)
	_update_pop()
	if style==37 or (critical and _age-delta<.18): queue_redraw()


func _update_pop() -> void:
	var pop := 1.-smoothstep(0.,.14 if critical else .1,_since_hit)
	scale = Vector2.ONE*scale_up*.77*(1.+pop*(.48 if critical else .32))


func _draw() -> void:
	var ink := color
	if critical:
		var flash := 1.-smoothstep(0.,.13,_age)
		ink = color.lerp(Color("ffe8f9"),flash*.78*Settings.hit_flash*.01)
		# Brief impact streaks frame the number without obscuring its digits.
		var t := clampf(_age/.18,0.,1.)
		if t<1. and Graphics.effects>0:
			for side in [-1.,1.]:
				for rise in [-1.,1.]:
					var start := Vector2(side*(_width*.5+8.+t*12.),-15.+rise*6.)
					draw_line(start,start+Vector2(side*11.,rise*5.)*(1.-t),Color(PINK,1.-t),3.)
	if style==23:
		ink = ink.lerp(Run.CHARACTERS[rider].accent,.46) if critical else Color(Run.mastery.GOLD[rider])
		preload("res://scripts/effects/mastery_fx.gd").icon(self,rider,Vector2(-_width*.5-15.,-13.),10.,ink)
	for layer in 2:
		for i in _digits.size():
			if style==37: ink = Color.from_hsv(fposmod(_age*1.25+i*.15,1.),.65,1.)
			var at := Vector2(i*24.-_width*.5-6.,-31.)
			var uv := Vector2(_digits[i],layer)*CELL
			draw_texture_rect_region(atlas,Rect2(at,CELL),Rect2(uv,CELL),Color.WHITE if layer==0 else ink)
