extends RefCounted
## Shared station displays. Nine-slice the actual train sign, leaving its interior
## transparent so the same bezel works around dynamic menus of different sizes.
const CAR = preload("res://art/ui/metro/car.png")
const INK := Color("110917")
const GLASS := Color("160d20")
const WHITE := Color("fff1fa")
const PINK := Color("ff3896")
const ROUTE := [PINK, Color("4de9fa"), Color("ffcd5d"), Color("de7aff"), Color("8ef4ab"), Color("ff7866")]
static var trim: StyleBoxTexture
static var face: FontFile


static func bezel() -> StyleBoxTexture:
	if not trim:
		var box := StyleBoxTexture.new()
		box.texture = CAR
		box.region_rect = Rect2(1199,173,473,461)
		box.draw_center = false
		box.set_texture_margin(SIDE_LEFT,46)
		box.set_texture_margin(SIDE_RIGHT,39)
		box.set_texture_margin(SIDE_TOP,55)
		box.set_texture_margin(SIDE_BOTTOM,47)
		box.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE_FIT
		box.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_STRETCH
		trim = box
	return trim


static func frame(c: CanvasItem, rect: Rect2, depth := 16, fill := true) -> void:
	if fill:
		c.draw_rect(rect,INK)
		for y in range(1,int(rect.size.y),4):
			c.draw_rect(Rect2(rect.position+Vector2(0,y),Vector2(rect.size.x,1)),Color("ee70c70a"))
	var scale := depth / 32.0
	c.draw_set_transform(rect.position,0,Vector2.ONE*scale)
	c.draw_style_box(bezel(),Rect2(Vector2.ZERO,rect.size/scale).grow_individual(42,40,36,36))
	c.draw_set_transform(Vector2.ZERO)


static func panel(c: Control, depth := 16) -> void:
	c.draw.connect(func(): frame(c,Rect2(Vector2.ZERO,c.size),depth))


static func stop(c: CanvasItem, at: Vector2, color: Color, radius := 10.0) -> void:
	c.draw_circle(at,radius+2,INK)
	c.draw_arc(at,radius,PI/8,TAU+PI/8,9,color,2.5,true)
	c.draw_circle(at,radius*.57,color)


static func marker(b: Control, index: int, x := 19.0) -> void:
	b.draw.connect(func():
		var tint: Color = ROUTE[index%ROUTE.size()]
		b.draw_line(Vector2(x,-5),Vector2(x,b.size.y+5),Color(tint,.65),3)
		stop(b,Vector2(x,b.size.y*.5),tint))


static func box(fill: Color, edge := Color.TRANSPARENT, margin := 0) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = edge
	style.set_border_width_all(1 if edge.a else 0)
	style.set_content_margin_all(margin)
	return style


static func button(b: Button, index: int, px := 26) -> void:
	b.add_theme_font_override("font",font())
	b.add_theme_font_size_override("font_size",px)
	b.add_theme_color_override("font_color",WHITE)
	b.add_theme_stylebox_override("normal",box(GLASS,Color("532447"),8))
	for state in ["hover","pressed","focus"]:
		b.add_theme_color_override("font_"+state+"_color",INK)
		b.add_theme_stylebox_override(state,box(PINK,PINK,8))
	marker(b,index)


# Original five-column LED alphabet. Each byte encodes one vertical column.
const CHARS := "ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789 -+./:[]%"
const COLUMNS := [
	"7e1111117e","7f49494936","3e41414122","7f4141221c","7f49494941","7f09090901",
	"3e41495172","7f0808087f","41417f4141","2040413f01","7f08142241","7f40404040",
	"7f020c027f","7f0408107f","3e4141413e","7f09090906","3e4151215e","7f09192946",
	"4649494931","01017f0101","3f4040403f","1f2040201f","7f2018207f","6314081463",
	"0304780403","6151494543","3e5149453e","00427f4000","6249514946","2241494936",
	"1814127f10","2745454539","3e49494932","0101710907","3649494936","264949493e",
	"0000000000","0808080808","08083e0808","0060600000","6010080403","0024240000",
	"007f414100","0041417f00","6313086463"
]


static func font() -> FontFile:
	if face:
		return face
	face = FontFile.new()
	face.fixed_size = 40
	face.fixed_size_scale_mode = TextServer.FIXED_SIZE_SCALE_ENABLED
	face.antialiasing = TextServer.FONT_ANTIALIASING_NONE
	face.set_cache_ascent(0,40,34)
	face.set_cache_descent(0,40,6)
	var sheet := Image.create(CHARS.length()*32,40,false,Image.FORMAT_RGBA8)
	for i in CHARS.length():
		for x in 5:
			var bits := String(COLUMNS[i]).substr(2*x,2).hex_to_int()
			for y in 7:
				if bits & (1<<y):
					sheet.fill_rect(Rect2i(i*32+2+x*5,2+y*4,7,5),Color.WHITE)
		var code := CHARS.unicode_at(i)
		for glyph in [code,CHARS.to_lower().unicode_at(i)]:
			face.set_glyph_advance(0,40,glyph,Vector2(30 if code != 32 else 16,0))
			face.set_glyph_offset(0,Vector2i(40,0),glyph,Vector2(0,-29))
			face.set_glyph_size(0,Vector2i(40,0),glyph,Vector2(28,40))
			face.set_glyph_uv_rect(0,Vector2i(40,0),glyph,Rect2(i*32,0,28,40))
			face.set_glyph_texture_idx(0,Vector2i(40,0),glyph,0)
	face.set_texture_image(0,Vector2i(40,0),0,sheet)
	face.fallbacks = [ThemeDB.fallback_font]
	return face
