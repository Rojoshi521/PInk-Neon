extends CanvasLayer
const Metro = preload("res://scripts/metro_ui.gd")
const Mutations = preload("res://scripts/map/mutations.gd")
const MutationArt = preload("res://scripts/map/mutation_art.gd")
var shimmer := Node2D.new()
var anim := 0.
## Preview the fixed offer at an open edge, then confirm the build.
signal picked(index: int)

const Inspector = preload("res://scripts/run/cell_inspector.gd")
const Rules = preload("res://scripts/map/cell_bonuses.gd")
const CellDB = preload("res://scripts/map/cell_db.gd")
const CellBuilder = preload("res://scripts/map/cell_builder.gd")
const Expansion = preload("res://scripts/map/city_expansion.gd")
const PieceBuilder = preload("res://scripts/map/piece_builder.gd")
const Symbols = preload("res://scripts/run/city_symbols.gd")
const MAP_AREA := Rect2(30,75,1026,498)
var mini
var _pen := preload("res://scripts/run/city_cartography.gd").new()
var _blocks := {}
var _patches := {}
var _surfaces := {}
var _levels := {}
var _order := []
var _world_center := Vector2.ZERO
var _zoom := 1.
const GOLD := Color("ffda60")
const DIM := Color("c6c3e4")
const CARD := Vector2(625,672)
const PICTURE := Vector2i(352, 300)
## The part of a piece the picture shows (piece-local pixels): the 7 x 7 tiles and the tall art
## standing at the back.
const FRAME := Rect2(-1006, -434, 2012, 1369)

var generator
var map_seed := 0
var locations := {}
var detail := Inspector.new()
var sites := {}
var selected := Vector2i.ZERO
var player_site := Vector2i.ZERO
var _board := Control.new()
var _map_panel := Control.new()
var _centers := {}
var _unit := 0.0
var _hover = null
var _tooltip := Node2D.new()
var _pointer := Vector2.INF
var _props := {}
const BASE := Vector2(1800,870)
const MINT := Color("60efdb")
const PINK := Color("ff67b3")
var existing := {}  # Occupied grid coordinates and their four edge levels.
var choices: Array = []     # piece dictionaries (piece_builder.gd)
var _root: Control
var _cards: Array = []


## What a piece plays like, as short tags: [[text, colour]].
static func tags(piece: Dictionary) -> Array:
	var lights := 0
	var cover := 0
	var high := false
	var indoors := false
	for c in piece.cells:
		var cell := PieceBuilder.resolve_cell(piece,c.id)
		var lc := PieceBuilder.light_and_cover(cell)
		lights += lc.x
		cover += lc.y
		for pr in cell.props:
			var what: String = pr[0]
			var file := what.substr(2).get_file() if what.contains(":") else what
			if what.begins_with("rise:") or (what.begins_with("p:") and (CellBuilder.CLIMBS.has(file) or CellBuilder.BUILDINGS.has(file))):
				high = true
			if file.begins_with("room_"):
				indoors = true
	var out := []
	if cover <= 4:
		out.append(["OPEN GROUND", Color(0.6, 1.0, 0.7)])
	elif cover <= 6:
		out.append(["SOME COVER", Color(1.0, 0.9, 0.5)])
	else:
		out.append(["LOTS OF COVER", Color(1.0, 0.6, 0.4)])
	if lights <= 1:
		out.append(["DARK", Color(0.6, 0.6, 1.0)])
	elif lights >= 4:
		out.append(["BRIGHT", Color(1.0, 1.0, 0.6)])
	else:
		out.append(["SOME LIGHT", Color(0.9, 0.85, 1.0)])
	if high:
		out.append(["HIGH GROUND", Color(0.5, 0.9, 1.0)])
	if indoors:
		out.append(["INDOORS", Color(0.8, 0.6, 1.0)])
	return out


class Card extends Control:
	const DETAILS := Rect2(24,586,212,62)
	const BUILD := Rect2(252,586,349,62)
	var piece: Dictionary
	var picker: Node
	var picture: SubViewport
	var tag_list: Array
	var services: Array
	var terrain_names := ""
	var hover := 0

	func _ready():
		mouse_exited.connect(func(): _focus(0))

	func _focus(button: int):
		if button==hover:
			return
		hover = button
		mouse_default_cursor_shape = CURSOR_POINTING_HAND if hover else CURSOR_ARROW
		if hover:
			MenuAudio.hover()
		queue_redraw()

	func _gui_input(event: InputEvent):
		if event is InputEventMouseMotion:
			_focus(1 if DETAILS.has_point(event.position) else (2 if BUILD.has_point(event.position) else 0))
		if event is InputEventMouseButton and event.pressed:
			if event.button_index==MOUSE_BUTTON_RIGHT:
				picker.inspect(0)
			elif event.button_index==MOUSE_BUTTON_LEFT:
				if DETAILS.has_point(event.position):
					picker.inspect(0)
				elif BUILD.has_point(event.position):
					picker.choose(0)

	func _text(x: float, y: float, copy: String, px: int, color: Color, width := 573., align := HORIZONTAL_ALIGNMENT_LEFT):
		var font := ThemeDB.fallback_font
		var length := font.get_string_size(copy,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
		var fs := mini(px,floori(px*width/maxf(1.,length)))
		draw_string(font,Vector2(x,y),copy,align,width,fs,color)

	func _draw():
		Metro.frame(self,Rect2(Vector2.ZERO,size),10)
		var rarity: String = piece.get("rarity","Common")
		var tint := Color(Rules.TIERS[rarity][0])
		var location: String = piece.get("location",CellDB.THEMES[piece.theme][0])
		var kind: String = piece.get("kind","Standard")
		var title := location if kind=="Standard" else kind+"  /  "+location
		_text(26,52,title.to_upper(),33,Metro.WHITE,410)
		_text(440,49,rarity.to_upper(),20,tint,160,HORIZONTAL_ALIGNMENT_RIGHT)
		var picture_area := Rect2(24,73,577,260)
		draw_rect(picture_area,Color("0b0919"))
		draw_rect(picture_area,Color(tint,.38),false,2)
		if piece.has("mutation"):
			var id: String = piece.mutation
			var info: Array = Mutations.DATA[id]
			var col := Mutations.tint(id)
			var links: Array = []
			for key in piece.mutation_links.values():
				if key not in links: links.append(key)
			if picture: draw_texture_rect(picture.get_texture(),Rect2(44,72,218,186),false)
			draw_rect(Rect2(26,239,573,92),Color(col,.115))
			draw_rect(Rect2(26,239,5,92),col)
			MutationArt.pose(self,info[5][0],Vector2(547,178),picker.anim,.42)
			_text(273,119,Mutations.grade(id).to_upper()+" MUTATION",17,col,201)
			_text(273,151,info[0].to_upper(),23,Metro.WHITE,207)
			for j in mini(2,links.size()):
				var link: Array = Mutations.LINKS[links[j]]
				_text(273,192+j*26,"LINK   /   "+link[0].to_upper(),18,Color(link[4]),307)
			_text(42,273,info[2],20,Metro.WHITE,543)
			_text(42,309,"ON CLEAR    "+piece.get("mutation_reward",info[3]),20,col,543)
		elif picture:
			draw_texture_rect(picture.get_texture(),Rect2(136,53,352,300),false)
		var blocks := Expansion.blocks(piece).size()
		_text(39,105,"%d BLOCK%s" % [blocks,"S" if blocks>1 else ""],16,DIM)
		if not piece.has("mutation"): _text(39,315,"L%d" % piece.base_level,17,DIM)
		var effect := Rules.tier_text(piece) if piece.has("rarity") else String(piece.layout)
		_text(26,373,effect,23,tint)
		_text(26,407,"  /  ".join(services) if services else terrain_names,20,DIM)
		draw_line(Vector2(25,428),Vector2(600,428),Color("49354f"),2)
		var perks: Array = piece.get("unlocks",[])
		if perks:
			var step := mini(58,134/perks.size())
			var y := 454
			for key in perks:
				var name := Rules.title(key)
				var bonus := Rules.reward(key)
				if step>=54:
					_text(26,y,"COMBO   /   "+name.to_upper(),18,PINK)
					_text(26,y+26,bonus,21,Metro.WHITE)
				else:
					_text(26,y,name+"   /   "+bonus,19,PINK)
				y += step
		else:
			_text(26,464,"TERRAIN" if services else "CELL FEATURES",18,MINT)
			_text(26,499,terrain_names if services else "   /   ".join(tag_list.map(func(t): return t[0])),20,Metro.WHITE)
		draw_rect(DETAILS,Color("583459") if hover==1 else Color("30243f"))
		draw_rect(BUILD,Metro.WHITE if hover==2 else MINT)
		_text(DETAILS.position.x,625,"I    DETAILS",21,Metro.WHITE,DETAILS.size.x,HORIZONTAL_ALIGNMENT_CENTER)
		_text(BUILD.position.x,625,"ENTER    BUILD",23,Metro.INK,BUILD.size.x,HORIZONTAL_ALIGNMENT_CENTER)


func _ready() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().paused = true
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.draw.connect(_draw_back)
	add_child(_root)
	_board.size = BASE
	_root.add_child(_board)
	_board.draw.connect(_headings)
	_map_panel.position = Vector2(24,109)
	_map_panel.size = Vector2(1086,672)
	_board.add_child(_map_panel)
	detail.picker = self
	detail.size = BASE
	detail.visible = false
	_board.add_child(detail)
	_map_panel.draw.connect(_draw_map)
	_map_panel.gui_input.connect(_map_input)
	_map_panel.add_child(shimmer)
	shimmer.draw.connect(_mutated_sites)
	_map_panel.add_child(_tooltip)
	_tooltip.draw.connect(func():
		if _pointer.is_finite():
			_pen.details.tooltip(_tooltip,_pointer,Rect2(Vector2.ZERO,_map_panel.size).grow(-8)))
	_map_panel.mouse_exited.connect(func():
		_hover = null
		_pointer = Vector2.INF
		_tooltip.queue_redraw()
		_map_panel.queue_redraw())
	_root.resized.connect(_fit)
	_fit()
	_layout_map()
	if not sites.is_empty():
		select_site(sites.keys()[0])


func _process(delta: float):
	var last := floori(anim*12.)
	anim += delta
	if last==floori(anim*12.) or detail.visible: return
	shimmer.queue_redraw()
	if _cards and _cards[0].piece.has("mutation"):
		_cards[0].queue_redraw()
		if not _cards[0].picture: return
		var state: Dictionary = _cards[0].picture.get_meta("mutation_view",{})
		if state:
			state.clock = anim
			state.floor_art.queue_redraw()
			state.sprite.queue_redraw()


func _mutated_sites():
	for site in sites:
		var offer: Dictionary = sites[site][0]
		if not offer.has("mutation") or not _centers.has(site): continue
		var point: Vector2 = _centers[site]
		var color := Mutations.tint(offer.mutation)
		var k := .5+.5*sin(anim*4.)
		var w := maxf(9.,_unit-9.)
		shimmer.draw_polyline(_ring(point,w),Color(color,.42+.48*k),3.,true)
		var mark := point+Vector2(w*.54,0)
		var radius := clampf(_unit*.115,5.,15.)
		shimmer.draw_circle(mark,radius+3.,Metro.INK)
		for i in 3:
			var arm := Vector2.from_angle(i*PI/3+anim*.44)*radius
			shimmer.draw_line(mark-arm,mark+arm,color,2.+k,true)
		if site==selected:
			for other in offer.mutation_links:
				if not _centers.has(other): continue
				var link: Array = Mutations.LINKS[offer.mutation_links[other]]
				shimmer.draw_polyline(_ring(_centers[other],w),Color(link[4]),3.,true)
				shimmer.draw_circle(point.lerp(_centers[other],.3+fmod(anim,.9)*.45),5.,Color(link[4]))


func _fit() -> void:
	var view := _root.get_viewport_rect().size
	var z := minf(view.x / BASE.x, view.y / BASE.y)
	_board.scale = Vector2.ONE * z
	_board.position = (view - BASE * z) * .5


func select_site(spot: Vector2i) -> void:
	if not sites.has(spot):
		return
	if is_node_ready() and spot != selected:
		MenuAudio.play("page")
	detail.hide()
	selected = spot
	choices = sites[spot]
	_clear_cards()
	_show_cards()
	_map_panel.queue_redraw()


func _clear_cards() -> void:
	for card in _cards:
		_board.remove_child(card)
		card.queue_free()
	_cards.clear()


func _show_cards() -> void:
	var card := Card.new()
	card.piece = choices[0]
	card.picker = self
	card.tag_list = tags(card.piece)
	card.services = Inspector.machines(card.piece)
	card.terrain_names = CellDB.get_cell(card.piece.cells[0].id).name
	if generator and card.piece.has("rarity"):
		generator.preview(card.piece,map_seed)
		var types := Inspector.terrain(card.piece)
		card.terrain_names = "  •  ".join(types.slice(0,3).map(func(k): return Inspector.LEGEND[k][0]))
		if types.size()>3:
			card.terrain_names += "  +%d" % (types.size()-3)
		elif not types:
			card.terrain_names = "Clear floor"
	card.position = Vector2(1150,109)
	card.size = CARD
	_board.add_child(card)
	_cards.append(card)
	if DisplayServer.get_name() != "headless":
		card.picture = _picture(card.piece,existing)
		card.add_child(card.picture)
		_quiet(card.picture)


# The piece, built off screen in its own little world, framed to fit the card.
static func _picture(piece: Dictionary, occupied := {}) -> SubViewport:
	var vp := SubViewport.new()
	vp.world_2d = World2D.new()
	vp.size = PICTURE
	vp.transparent_bg = true
	vp.process_mode = Node.PROCESS_MODE_DISABLED       # nothing in it runs: it's only a picture
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	vp.msaa_2d = Viewport.MSAA_4X
	var holder := Node2D.new()
	holder.y_sort_enabled = true
	var frame := FRAME
	var grid: Dictionary = occupied.duplicate()
	var blocks := Expansion.blocks(piece)
	for part in blocks:
		grid[part.get("site",Vector2i.ZERO)] = true
	for part in blocks:
		var delta: Vector2i = (part.get("site",Vector2i.ZERO)-piece.get("site",Vector2i.ZERO))*PieceBuilder.SIZE
		var pos := CellBuilder.tile_pos(delta.x,delta.y)
		var node := PieceBuilder.build(part,part.get("seed",0))
		if part.has("mutation"):
			var state := MutationArt.setup(node,part,Vector2.ZERO)
			state.active = true
			if state.id in ["blackout","abandoned"]:
				node.ready.connect(MutationArt.dim_preview.bind(node,state.id))
			vp.set_meta("mutation_view",state)
		node.get_node("Rim").connect_grid(part.get("site",Vector2i.ZERO),grid)
		if part.has("metro_tile"):
			var entry := preload("res://scripts/map/subway_entrance.gd").new()
			var tile: Vector2i = part.metro_tile
			entry.place(CellBuilder.tile_pos(tile.x,tile.y)-Vector2.DOWN*part.base_level*CellBuilder.Elevation.STEP,0.)
			entry.z_index = 1
			node.add_child(entry)
		if part.get("terrain_plan",[]):
			var floor_art := Node2D.new()
			floor_art.z_index = -8
			floor_art.draw.connect(_draw_terrain.bind(floor_art,part))
			node.add_child(floor_art)
		node.position = pos
		holder.add_child(node)
		for corner in PieceBuilder.outline():
			frame = frame.expand(pos+corner).expand(pos+corner-Vector2(0,360))
	# Include the outboard skyline, raised floor and lower facade in the card.
	var lift: float = piece.get("base_level",0) * CellBuilder.Elevation.STEP
	frame = frame.grow_individual(80,64+lift,80,145)
	var z := minf(PICTURE.x / frame.size.x, PICTURE.y / frame.size.y)
	holder.scale = Vector2(z, z)
	holder.position = Vector2(PICTURE) / 2.0 - frame.get_center() * z
	vp.add_child(holder)

	return vp


static func _draw_terrain(c: Node2D, part: Dictionary):
	for tile in part.terrain_plan:
		var key: Vector2i = tile.key-part.site*PieceBuilder.SIZE
		var pos: Vector2 = CellBuilder.tile_pos(key.x,key.y)-Vector2.DOWN*tile.lift
		Inspector.Paint.floor_tile(c,tile,pos,.6,false)


func inspect(i: int):
	if i<0 or not choices[i].has("rarity"):
		detail.hide()
		return
	detail.index = i
	detail.scroll = 0
	detail.move_to_front()
	detail.show()
	detail.queue_redraw()


func _input(event: InputEvent):
	if not event is InputEventKey or not event.pressed or event.echo or not _cards:
		return
	var key: int = event.physical_keycode
	match key:
		KEY_ESCAPE:
			if not detail.visible:
				return
			inspect(-1)
		KEY_I:
			inspect(-1 if detail.visible else 0)
		KEY_ENTER,KEY_KP_ENTER:
			choose(0)
		KEY_LEFT,KEY_RIGHT:
			var inspecting := detail.visible
			var keys := sites.keys()
			var step := 1 if key==KEY_RIGHT else -1
			select_site(keys[posmod(keys.find(selected)+step,keys.size())])
			if inspecting:
				inspect(0)
		_: return
	get_viewport().set_input_as_handled()


# Lamps and stairs in the picture mustn't count as part of the real map (the player's light
# exposure, enemy pathfinding and the minimap look them up by group).
func _quiet(n: Node) -> void:
	for g in ["light_fixture", "walkable", "elevation", "vaultable"]:
		if n.is_in_group(g):
			n.remove_from_group(g)
	for c in n.get_children():
		_quiet(c)


func choose(i: int) -> void:
	if i!=0 or _cards.is_empty():
		return
	detail.hide()
	_clear_cards()
	get_tree().paused = false
	MenuAudio.play("route")
	picked.emit(i)
	queue_free()


func _draw_back() -> void:
	var view := _root.get_viewport_rect().size
	_root.draw_rect(Rect2(Vector2.ZERO, view), Color(0.03, 0.0, 0.05, 0.92))


func _headings() -> void:
	_board.draw_string(Metro.font(),Vector2(24,67),"EXPAND THE CITY",HORIZONTAL_ALIGNMENT_LEFT,-1,46,PINK)
	_board.draw_string(ThemeDB.fallback_font,Vector2(24,837),"Click a site to preview it    /    ←  →   Browse sites    /    I   Details    /    Enter   Build",HORIZONTAL_ALIGNMENT_LEFT,-1,21,DIM)


func _map_input(event: InputEvent) -> void:
	if not (event is InputEventMouseMotion or event is InputEventMouseButton):
		return
	var previous = _hover
	_pointer = event.position
	_tooltip.queue_redraw()
	_hover = null
	# Hit the foremost floor when two elevations overlap.
	for i in range(_order.size()-1,-1,-1):
		var spot: Vector2i = _order[i]
		var d: Vector2 = (event.position - _centers[spot]).abs()
		if d.x + d.y * 2 <= _unit:
			_hover = spot
			break
	var selectable := _hover!=null and sites.has(_hover)
	_map_panel.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if selectable else Control.CURSOR_ARROW
	if selectable and _hover != previous:
		MenuAudio.hover()
	if selectable and _hover!=selected and event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		select_site(_hover)
	if previous!=_hover:
		_map_panel.queue_redraw()


func _draw_map() -> void:
	var m := _map_panel
	Metro.frame(m,Rect2(Vector2.ZERO,m.size),10)
	var font := ThemeDB.fallback_font
	m.draw_rect(Rect2(0,0,m.size.x,62),Color("261a3a"))
	m.draw_rect(Rect2(0,0,6,62),PINK)
	m.draw_rect(Rect2(0,62,m.size.x,528),Color("100e20"))
	for x in 23:
		for y in 11:
			m.draw_circle(Vector2(16+x*48,86+y*48),1.3,Color("342948"))
	m.draw_string(Metro.font(),Vector2(28,41),"CITY MAP",HORIZONTAL_ALIGNMENT_LEFT,-1,24,Metro.WHITE)
	m.draw_string(font,Vector2(28,39),"%d OPEN SITES" % sites.size(),HORIZONTAL_ALIGNMENT_RIGHT,1030,20,MINT)
	if _hover!=null:
		var caption: String = locations.get(_hover,"")
		if sites.has(_hover):
			var piece: Dictionary = sites[_hover][0]
			caption = "%s    /    %s" % [piece.get("location",piece.theme),piece.get("rarity",piece.kind)]
			if piece.has("mutation"): caption = Mutations.DATA[piece.mutation][0]+" "+caption
		caption += "    /    L%d" % _levels[_hover]
		m.draw_string(font,Vector2(218,39),caption.to_upper(),HORIZONTAL_ALIGNMENT_CENTER,650,19,Metro.WHITE)
	_draw_city()
	m.draw_line(Vector2(27,591),Vector2(1058,591),Color("49354f"),2)
	var x := 40
	for item in [["You",Color.WHITE],["Open",MINT],["Combo",PINK],["Legendary",GOLD],["Selected",Color.WHITE]]:
		var pos := Vector2(x,630)
		if item[0]=="You":
			Symbols.player(m,pos,Vector2(.8,-.6))
		elif item[0]=="Selected":
			m.draw_polyline(_ring(pos,19),Color.WHITE,3,true)
		else:
			_symbol(pos,item[0],item[1],11.)
		m.draw_string(font,pos+Vector2(25,7),item[0],HORIZONTAL_ALIGNMENT_LEFT,-1,20,item[1])
		x += 158 if x<400 else 186
	Symbols.icon(m,Vector2(903,630),"mutation",true)
	m.draw_string(font,Vector2(928,637),"Mutation",HORIZONTAL_ALIGNMENT_LEFT,124,20,Color("da9fff"))


func _ring(p: Vector2, radius: float) -> PackedVector2Array:
	var u := Vector2(radius,0)
	var v := Vector2(0,radius*.5)
	return PackedVector2Array([p-u,p-v,p+u,p+v,p-u])


func _symbol(p: Vector2, kind: String, color: Color, r: float):
	var m := _map_panel
	var width := clampf(r*.32,1.6,4.)
	match kind:
		"Legendary":
			var star := PackedVector2Array()
			for i in 10:
				star.append(p+Vector2.UP.rotated(i*PI/5.)*r*(1.22 if i%2==0 else .55))
			m.draw_colored_polygon(star,color)
		"Combo":
			for sign in [-1,1]:
				m.draw_arc(p+Vector2(sign*r*.52,0),r*.72,0,TAU,24,color,width,true)
		_:
			for axis in [Vector2.RIGHT,Vector2.DOWN]:
				m.draw_line(p-axis*r,p+axis*r,color,width,true)


func _draw_city():
	var m := _map_panel
	_pen.begin(m,self)
	for at in _order:
		if _blocks.has(at):
			_pen.draw_block(mini,_blocks[at],-1,_patches[at])
			continue
		var origin := _origin(at)
		_pen.draw_floor(origin,PieceBuilder.outline(),_levels[at],PieceBuilder.SIZE)
		if sites.has(at):
			_pen.preview_cover(_props[at],origin,_levels[at])
		_pen.draw_patches(_patches[at])
		for surface in _surfaces[at]:
			_pen.draw_surface(surface.transform,surface.base,surface.top,surface.level,surface.ramp)
		if sites.has(at):
			var col := _offer_color(sites[at][0])
			m.draw_colored_polygon(_ring(_centers[at],_unit-2).slice(0,4),Color(col,.27 if at==_hover or at==selected else .14))
	if mini:
		_pen.features(m,mini)
	for at in sites:
		_pen.preview_markers(_props[at],_origin(at),_levels[at],sites[at][0],_unit)
		if at!=selected:
			_draw_offer(at)
	if sites.has(selected):
		var chains: Dictionary = sites[selected][0].get("chains",{})
		for key in chains:
			for site in chains[key]:
				if _centers.has(site):
					m.draw_polyline(_ring(_centers[site],_unit-9),Color(Rules.TRIOS[key][3]),3,true)
					if _unit>=90. and existing.has(site) and locations.has(site):
						_site_label(_centers[site],locations[site])
		_draw_offer(selected)
	if mini:
		for mark in mini.marks:
			if mark.kind in ["shop","landmark","station","subway","hole","hazard","supply","district","secret"]:
				var point := project(mark.pos,mark.lift)
				Symbols.icon(m,point,mark.kind,_unit>130)
				_pen.details.marker(point,mark,Color(Symbols.COLORS[mark.kind]),11. if _unit>130 else 8.)
		Symbols.player(m,project(mini.actor.global_position,mini.actor.height),mini.actor.facing_vector())
	elif _centers.has(player_site):
		Symbols.player(m,_centers[player_site],Vector2(.8,-.6))


func _offer_color(offer: Dictionary) -> Color:
	if offer.get("rarity")=="Legendary":
		return GOLD
	return MINT if offer.get("unlocks",[]).is_empty() else PINK


func _draw_offer(at: Vector2i):
	var m := _map_panel
	var offer: Dictionary = sites[at][0]
	var combo: bool = not offer.get("unlocks",[]).is_empty()
	var legendary: bool = offer.get("rarity")=="Legendary"
	var p: Vector2 = _centers[at]
	var col := _offer_color(offer)
	var ring := _ring(p,_unit-4)
	m.draw_polyline(ring,col,3 if combo or legendary else 1.8,true)
	if at==selected:
		m.draw_polyline(_ring(p,_unit+1),Color.WHITE,3,true)
	var r := minf(14,_unit*.18)
	var show_name := _unit>=105 and offer.has("location")
	var center := p-Vector2(0,10 if show_name else 0)
	if legendary and combo:
		var arm := Vector2(r,0.)
		m.draw_line(center-arm,center+arm,Metro.INK,r*2.9,true)
		for end in [center-arm,center+arm]:
			m.draw_circle(end,r*1.45,Metro.INK,true,-1,true)
		_symbol(center-arm,"Legendary",GOLD,r*.74)
		_symbol(center+arm,"Combo",PINK,r*.74)
	else:
		m.draw_circle(center,r*1.5,Metro.INK,true,-1,true)
		_symbol(center,"Legendary" if legendary else ("Combo" if combo else "Open"),col,r)
	if show_name:
		_site_label(p,offer.location)


func _site_label(point: Vector2, caption: String):
	var font := ThemeDB.fallback_font
	var w := font.get_string_size(caption,HORIZONTAL_ALIGNMENT_LEFT,-1,19).x
	var fs := mini(19,floori(19.*_unit*.85/w))
	var pos := point+Vector2(-_unit*.5,29)
	_map_panel.draw_string_outline(font,pos,caption,HORIZONTAL_ALIGNMENT_CENTER,_unit,fs,5,Metro.INK)
	_map_panel.draw_string(font,pos,caption,HORIZONTAL_ALIGNMENT_CENTER,_unit,fs,Metro.WHITE)


func project(point: Vector2, lift := 0.) -> Vector2:
	return MAP_AREA.get_center()+(point-Vector2.DOWN*lift-_world_center)*_zoom


func _origin(at: Vector2i) -> Vector2:
	return CellBuilder.tile_pos(at.x*PieceBuilder.SIZE,at.y*PieceBuilder.SIZE)


func _layout_map():
	_order = existing.keys()+sites.keys()
	_order.sort_custom(func(a,b): return a.x+a.y<b.x+b.y)
	for at in _order:
		_patches[at] = []
		_surfaces[at] = []
		_levels[at] = 0
	if mini:
		# The HUD may still have the boss arena cached when the picker opens.
		mini.refresh()
		for block in mini.blocks:
			var at: Vector2i = block.get_meta("grid")
			_blocks[at] = block
			_levels[at] = block.get_meta("piece").base_level
		for tile in mini.director.terrain.tiles.values():
			var at := Vector2i((Vector2(tile.key)/PieceBuilder.SIZE).floor())
			if _blocks.has(at):
				_patches[at].append(tile)
	var bounds: Rect2 = mini.bounds if mini else Rect2()
	for at in _order:
		var origin := _origin(at)
		if sites.has(at):
			bounds = _plan_offer(at,origin,bounds)
		for corner in PieceBuilder.outline():
			bounds = bounds.expand(origin+corner)
			bounds = bounds.expand(origin+corner-Vector2.DOWN*_levels[at]*CellBuilder.Elevation.STEP)
	_world_center = bounds.get_center()
	_zoom = minf(MAP_AREA.size.x/bounds.size.x,MAP_AREA.size.y/bounds.size.y)
	_unit = CellBuilder.TILE_W*PieceBuilder.SIZE*_zoom
	for at in _order:
		_centers[at] = project(_origin(at)+CellBuilder.tile_pos(3,3),_levels[at]*CellBuilder.Elevation.STEP)


# Project only the offer's anchor on the map. The right preview shows all
# extension blocks, which may overlap other selectable sites.
func _plan_offer(at: Vector2i, origin: Vector2, bounds: Rect2) -> Rect2:
	var piece: Dictionary = sites[at][0]
	_levels[at] = piece.base_level
	if generator and piece.has("rarity"):
		generator.preview(piece,map_seed)
	for tile in piece.get("terrain_plan",[]):
		if Vector2i((Vector2(tile.key)/PieceBuilder.SIZE).floor())==at:
			_patches[at].append(tile)
	var cell := PieceBuilder.resolve_cell(piece,piece.cells[0].id)
	_props[at] = cell
	for prop in cell.props:
		if not prop[0].begins_with(CellBuilder.Elevation.PREFIX):
			continue
		var art := CellBuilder.Elevation.new()
		art.setup(prop[0],prop[4])
		var pos: Vector2 = origin+CellBuilder.tile_pos(prop[1],prop[2])-Vector2.DOWN*piece.base_level*CellBuilder.Elevation.STEP
		for point in art.top:
			bounds = bounds.expand(pos+point)
		_surfaces[at].append({"transform":Transform2D(0.,pos),"base":art.base,"top":art.top,
			"level":piece.base_level+art.level,"ramp":art.start_level!=art.level})
		art.free()
	_surfaces[at].sort_custom(func(a,b): return a.transform.origin.y<b.transform.origin.y)
	return bounds
