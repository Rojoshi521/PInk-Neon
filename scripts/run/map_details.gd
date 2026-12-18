extends RefCounted
## Hit regions are recorded in the same local coordinates and paint order as
## the map. Dynamic symbols move independently of the cached terrain layer.
const CB = preload("res://scripts/map/cell_builder.gd")
const Stations = preload("res://scripts/run/station_db.gd")
const Ink := Color("0d0a1b")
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
const TRAVEL := {
	"Jump pad":"Launch to a higher platform",
	"Elevator":"Ride between floors",
	"Grind":"Grind between rooftops",
	"Zip line":"Ride the cable between rooftops",
	"Drop":"Drop to the lower floor",
}
var regions := []
var region_offset := Vector2.ZERO
var icons := []
var travel_icons := []


func area(poly: PackedVector2Array, title: String, text: String, tint: Color, level: int):
	regions.append({"poly":poly,"name":title,"text":text,"tint":tint,"level":level})


func icon(at: Vector2, radius: float, title: String, text: String, tint: Color, lift: float):
	icons.append({"point":at,"radius":radius,"name":title,"text":text,"tint":tint,"level":roundi(lift/CB.Elevation.STEP)})


func marker(at: Vector2, mark: Dictionary, tint: Color, radius: float):
	var title: String = mark.name
	var text: String = mark.get("description","")
	if mark.has("surface"):
		var surface: Array = LEGEND[mark.surface]
		if title!=surface[0]:
			title = surface[0]+"  /  "+title
		text = surface[1]
	icon(at,radius,title,text,tint,mark.lift)


func at_pixel(pixel: Vector2) -> Dictionary:
	var nearest := {}
	var best := INF
	for i in range(icons.size()-1,-1,-1):
		var item: Dictionary = icons[i]
		var d := pixel.distance_to(item.point)
		if d<=item.radius and d<best:
			nearest = item
			best = d
	pixel -= region_offset
	# Cached route stops pan with the terrain. Moving markers win ties.
	for item in travel_icons:
		var d := pixel.distance_to(item.point)
		if d<=item.radius and d<best:
			nearest = item
			best = d
	if nearest:
		return nearest
	for i in range(regions.size()-1,-1,-1):
		var item: Dictionary = regions[i]
		if Geometry2D.is_point_in_polygon(pixel,item.poly):
			return item if item.name else {}
	return {}


func tooltip(c: CanvasItem, pixel: Vector2, limits: Rect2):
	var hit := at_pixel(pixel)
	if hit.is_empty():
		return
	var font := ThemeDB.fallback_font
	var title := "%s    /    L%d" % [hit.name,hit.level]
	var lines := PackedStringArray()
	var line := ""
	var width := font.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,19).x
	for word in hit.text.split(" ",false):
		var next: String = word if line.is_empty() else line+" "+word
		if font.get_string_size(next,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x>330 and line:
			lines.append(line)
			line = word
		else:
			line = next
	if line:
		lines.append(line)
	for row in lines:
		width = maxf(width,font.get_string_size(row,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x)
	var size := Vector2(ceilf(width)+32,42+lines.size()*22)
	var pos := pixel+Vector2(17,17)
	if pos.x+size.x>limits.end.x:
		pos.x = pixel.x-size.x-17
	if pos.y+size.y>limits.end.y:
		pos.y = pixel.y-size.y-17
	pos = pos.clamp(limits.position,limits.end-size).round()
	if hit.has("poly"):
		var outline: PackedVector2Array = hit.poly.duplicate()
		outline.append(outline[0])
		c.draw_polyline(outline,Color.WHITE,2,true)
	else:
		c.draw_arc(hit.point,hit.radius+1,0,TAU,24,Color.WHITE,1.5,true)
	var rect := Rect2(pos,size)
	c.draw_rect(rect.grow(3),Color("080512bb"))
	c.draw_rect(rect,Ink)
	c.draw_rect(rect,hit.tint,false,1.5)
	c.draw_rect(Rect2(pos,Vector2(5,size.y)),hit.tint)
	c.draw_string(font,pos+Vector2(16,27),title,HORIZONTAL_ALIGNMENT_LEFT,-1,19,Color.WHITE)
	for i in lines.size():
		c.draw_string(font,pos+Vector2(16,51+22*i),lines[i],HORIZONTAL_ALIGNMENT_LEFT,-1,16,Color("d7d8f3"))
