extends Control
## Read only the frozen choice. Inspecting, switching or dismissing never
## consumes a roll or registers objects with the gameplay world.
const Rules = preload("res://scripts/map/cell_bonuses.gd")
const Paint = preload("res://scripts/map/terrain_paint.gd")
const Metro = preload("res://scripts/metro_ui.gd")
const MINT := Color("60efdb")
const DIM := Color("b6aecf")
const PINK := Color("ff78bd")
const LEGEND := {
	"water":["Water","Conducts electricity"],"oil":["Oil","Shoot to ignite connected oil"],
	"ice":["Ice","Extends dashes"],"steam":["Steam","Hides you until you attack"],
	"shock":["Power grid","Flashes before electrifying"],"gravity":["Gravity","Pulls actors and shots"],
	"belt":["Conveyor","Moves actors and loot"],"slime":["Slime","Slows movement, boosts knockback"],
	"heat":["Hot metal","Heats up underfoot"],"glass":["Glass","Deflects projectiles"],
	"vent":["Air vent","F   Launch to a deck"],"rail":["Neon rail","F   Grind along the track"],
	"hole":["Manhole","F   Travel between manholes"],"flux":["Flux field","Alternates pull and push"],
	"clinic":["Healing station","Walk on to heal once per round"],"garden":["Garden","Stand here to recover HP"],
}
var picker
var index := 0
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
	label(36,68,"%02d    /    %s" % [index+1,piece.location.to_upper()],43,ink)
	label(624,63,"%s    •    %s" % [piece.rarity.to_upper(),piece.kind.to_upper()],26,ink)
	label(1240,62,"CELL PREVIEW    /    %d OF %d" % [index+1,picker.choices.size()],21,DIM)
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
	var step := mini(45,440/maxi(1,types.size()))
	for key in types:
		var tint := Color(Paint.COLORS[key])
		Metro.stop(self,Vector2(657,y-7),tint,7)
		label(681,y,LEGEND[key][0],20,tint,144)
		label(833,y,LEGEND[key][1],19,Metro.WHITE,323)
		y += step
	if types.is_empty():
		label(647,y,"Clear floor",21,DIM)
	label(1234,153,"ON PLACEMENT",23,MINT)
	label(1234,196,Rules.tier_text(piece),22,ink,500)
	y = 235
	for name in card.services:
		label(1234,y,"Service   /   "+name,20,Metro.WHITE,501)
		y += 32
	for key in piece.unlocks:
		var pair: Array = Rules.PAIRS[key]
		label(1234,y,"3 connected commercial cells" if key=="shops" else pair[0]+" + "+pair[1],18,DIM)
		label(1234,y+26,pair[2],21,MINT,505)
		y += 62
	y = maxi(344,y+16)
	draw_line(Vector2(1234,y),Vector2(1740,y),Color("51405b"))
	label(1234,y+41,"FUTURE CONNECTIONS",21,PINK)
	y += 80
	for hint in piece.potential:
		label(1234,y,hint,20,Metro.WHITE,505)
		y += 33
	if not piece.potential:
		label(1234,y,"No additional pairings for this block",19,DIM)
	draw_rect(BACK,Color("382344"))
	draw_rect(BUILD,ink)
	label(70,749,"ESC    /    BACK",22)
	label(1493,749,"ENTER    /    BUILD",23,Metro.INK)
	label(653,749,"←   →     Compare cards     •     1 – 3     Select",21,DIM)


func _gui_input(event: InputEvent):
	if event is InputEventMouseButton and event.pressed:
		if event.button_index==MOUSE_BUTTON_RIGHT or BACK.has_point(event.position):
			picker.inspect(-1)
		elif event.button_index==MOUSE_BUTTON_LEFT and BUILD.has_point(event.position):
			picker.choose(index)
		accept_event()
