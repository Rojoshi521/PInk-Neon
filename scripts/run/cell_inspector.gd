extends Control
## Read only the frozen choice. Inspecting, switching or dismissing never
## consumes a roll or registers objects with the gameplay world.
const Rules = preload("res://scripts/map/cell_bonuses.gd")
const Paint = preload("res://scripts/map/terrain_paint.gd")
const Metro = preload("res://scripts/metro_ui.gd")
const MINT := Color("60efdb")
const DIM := Color("b6aecf")
const PINK := Color("ff78bd")
const LEGEND = preload("res://scripts/run/map_details.gd").LEGEND
var picker
var index := 0
var scroll := 0
var max_scroll := 0
const BACK := Rect2(35,710,245,62)
const BUILD := Rect2(1450,710,315,62)


static func terrain(piece: Dictionary) -> Array:
	var found := {}
	for part in Rules.Expansion.blocks(piece):
		for tile in part.get("terrain_plan",[]):
			found[tile.kind] = true
	return found.keys()


static func entrance(piece: Dictionary, edge: int) -> String:
	var side: String = Rules.Builder.CellDB.Network.SIDES[edge]
	var level := Rules.Builder.levels(piece)[edge]
	if level!="0" or Rules.Builder.segment_open(piece,side,0) or Rules.Builder.segment_open(piece,side,1):
		return "L"+level
	return "—"


static func machines(piece: Dictionary) -> Array:
	var names := []
	for part in Rules.Expansion.blocks(piece):
		for prop in Rules.Builder.resolve_cell(part,part.cells[0].id).props:
			var id := Rules.Builder.Stations.kind(prop[0])
			if id:
				names.append(Rules.Builder.Stations.info(id)[0])
		if part.get("location")=="Subway":
			names.append("Subway station")
	return names


func label(x: float, y: float, copy: String, px := 21, color := Metro.WHITE, width := 520):
	var font := ThemeDB.fallback_font
	var w := font.get_string_size(copy,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
	var fs := mini(px,floori(px*width/maxf(1.,w)))
	draw_string(font,Vector2(x,y),copy,HORIZONTAL_ALIGNMENT_LEFT,width,fs,color)


func _draw():
	var card = picker._cards[index]
	var piece: Dictionary = card.piece
	var ink := Color(Rules.TIERS[piece.rarity][0])
	draw_rect(Rect2(Vector2.ZERO,size),Color("10091b"))
	label(36,68,piece.location.to_upper(),43,ink)
	label(624,63,"%s    •    %s" % [piece.rarity.to_upper(),piece.kind.to_upper()],26,ink)
	label(1240,62,"SITE    /    %d OF %d" % [picker.sites.keys().find(piece.site)+1,picker.sites.size()],21,DIM)
	for x in [35,622,1209]:
		Metro.frame(self,Rect2(x,108,556,559),9)
	if card.picture:
		draw_texture_rect(card.picture.get_texture(),Rect2(119,115,387,330),false)
	var peak: int = piece.base_level
	for prop in Rules.Builder.resolve_cell(piece,piece.cells[0].id).props:
		if prop[0].begins_with("rise:"):
			peak = maxi(peak,piece.base_level+int(prop[0].right(1)))
	label(59,151,"FLOOR L%d    /    TOP L%d" % [piece.base_level,peak],18,ink)
	label(59,454,"ENTRANCES    /    L0 IS STREET LEVEL",18,MINT)
	for i in 4:
		label(345+i*58,489,Rules.Builder.CellDB.Network.SIDES[i].to_upper(),17,DIM)
	var y := 489
	var blocks := Rules.Expansion.blocks(piece)
	for part in blocks:
		y += 30
		label(59,y,"%s   (%d, %d)" % [part.location,part.site.x,part.site.y],19,Metro.WHITE,269)
		for i in 4:
			var at: Vector2i = part.site + Vector2i(Rules.Builder.CellDB.Network.AXES[i])
			var joined: bool = picker.existing.has(at) or blocks.any(func(p): return p.site==at)
			label(345+i*58,y,entrance(part,i),19,MINT if joined else DIM)
	label(59,645,"Mint links are joined   /   Gray exits are open for expansion",17,DIM,507)
	label(647,153,"TERRAIN & INTERACTIONS",23,MINT)
	y = 198
	var types := terrain(piece)
	var step := mini(45,(274 if piece.has("mutation") else 440)/maxi(1,types.size()))
	for key in types:
		var tint := Color(Paint.COLORS[key])
		Metro.stop(self,Vector2(657,y-7),tint,7)
		label(681,y,LEGEND[key][0],20,tint,144)
		label(833,y,LEGEND[key][1],19,Metro.WHITE,323)
		y += step
	if types.is_empty():
		label(647,y,"Clear floor",21,DIM)
	if piece.has("mutation"):
		var data = preload("res://scripts/map/mutations.gd")
		var info: Array = data.DATA[piece.mutation]
		var color := data.tint(piece.mutation)
		y = 497
		label(647,y,info[0].to_upper()+"    /    "+data.grade(piece.mutation),21,color,500)
		label(647,y+29,info[2],19,Metro.WHITE,500)
		label(647,y+56,"On clear   /   "+piece.get("mutation_reward",info[3]),19,color,500)
		var shown := []
		for key in data.LINKS:
			var row: Array = data.LINKS[key]
			if piece.mutation not in [row[1],row[2]]: continue
			var partner: String = row[1] if piece.mutation==row[2] else row[2]
			var active: bool = key in piece.mutation_links.values()
			var copy: String = row[0]+"  /  "+row[3] if active else "Pair with "+data.DATA[partner][0]+" for "+row[0]
			label(647,y+91+shown.size()*31,copy,19,Color(row[4]) if active else DIM,500)
			shown.append(key)
	label(1234,153,"ON PLACEMENT",23,MINT)
	label(1234,196,Rules.tier_text(piece),22,ink,500)
	y = 235
	if card.services:
		label(1234,y,"Services   /   "+" • ".join(card.services),20,Metro.WHITE,501)
		y += 32
	var compact: bool = piece.unlocks.size()>4
	for key in piece.unlocks:
		var title := Rules.title(key)
		if Rules.TRIOS.has(key):
			title += "   /   "+" + ".join(Rules.TRIOS[key][1])
		if compact:
			label(1234,y,Rules.title(key)+"  /  "+Rules.reward(key),19,MINT,505)
			y += 32
		else:
			label(1234,y,title,18,DIM,505)
			label(1234,y+24,Rules.reward(key),21,MINT,505)
			y += 54
	y = maxi(344,y+12)
	draw_line(Vector2(1234,y),Vector2(1740,y),Color("51405b"))
	var limit := maxi(1,(650-y-72)/31+1)
	max_scroll = maxi(0,piece.potential.size()-limit)
	label(1234,y+36,"FUTURE CONNECTIONS",21,PINK)
	if max_scroll>0:
		label(1512,y+36,"Wheel   %d–%d / %d" % [scroll+1,scroll+limit,piece.potential.size()],16,DIM,220)
	y += 72
	for hint in piece.potential.slice(scroll,scroll+limit):
		label(1234,y,hint,20,Metro.WHITE,505)
		y += 31
	if not piece.potential:
		label(1234,y,"No additional pairings for this block",19,DIM)
	draw_rect(BACK,Color("382344"))
	draw_rect(BUILD,ink)
	label(70,749,"ESC    /    BACK",22)
	label(1493,749,"ENTER    /    BUILD",23,Metro.INK)
	label(653,749,"←   →     Browse adjacent sites",21,DIM)


func _gui_input(event: InputEvent):
	if event is InputEventMouseButton and event.pressed:
		if event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			scroll = clampi(scroll+(1 if event.button_index==MOUSE_BUTTON_WHEEL_DOWN else -1),0,max_scroll)
			queue_redraw()
		elif event.button_index==MOUSE_BUTTON_RIGHT or BACK.has_point(event.position):
			picker.inspect(-1)
		elif event.button_index==MOUSE_BUTTON_LEFT and BUILD.has_point(event.position):
			picker.choose(index)
		accept_event()
