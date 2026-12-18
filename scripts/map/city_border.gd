extends Node2D
## Exterior dressing for one exposed face. Everything stays behind the floor,
## including at concave corners and when another street sits above this one.
const Building = preload("res://scripts/map/border_building.gd")
const Art = preload("res://scripts/map/city_art.gd")
const Grid = preload("res://scripts/map/cell_grid.gd")
const W := Grid.W
const INK := Color("0d1020")
# Detail along the sill, light, reflected colour, repeating skyline.
const THEMES := {
	"Chemical Refinery":["pipes","f977ce","aa648d",["plant","grid","factory","freezer"]],
	"Cryogenic Storage":["canal","7effff","6592dc",["freezer","relay","garage","freezer"]],
	"Power Substation":["coils","ffe251","9787bd",["grid","plant","relay","grid"]],
	"Waste Processing Plant":["freight","b9f446","81a857",["salvage","garage","salvage","factory"]],
	"Hydroponics Laboratory":["leaves","52ffca","60b0ab",["pharmacy","clinic","hut","museum"]],
	"Fuel Depot":["pipes","ffad37","b46353",["garage","plant","factory","repair"]],
	"Magnetic Foundry":["coils","ec84ff","8267bd",["factory","tower","grid","relay"]],
	"Reactor District":["runway","ff5c67","c05c99",["plant","tower","relay","plant"]],
	"Street":["windows","ff93be","897db8",["corner","diner","flats","grocery","corner_flats"]],
	"Arcade":["pixels","53ebff","b686e6",["arcade","electronics","arcade","store"]],
	"Casino":["marquee","ffcc70","db83bc",["hotel","bar","bank","hotel"]],
	"Nightclub":["sound","ff5ec6","a279da",["club","bar","hotel","club"]],
	"Factory":["pipes","ff924e","ba8182",["factory","plant","freezer","plant"]],
	"Warehouse":["freight","ffc452","a38f93",["garage","salvage","factory","garage"]],
	"Power plant":["coils","88f8ff","729cba",["plant","grid","relay","plant"]],
	"Hospital":["clinic","67f7dc","85c1cf",["hq","pharmacy","clinic","office"]],
	"Residential":["windows","ffce83","9d8ab5",["flats","corner_flats","grocery","flats"]],
	"Rooftop":["runway","91d7ff","809cce",["tower","hut","office","tower","hangar"]],
	"Subway":["rail","52edcf","8597bf",["metro","subway","tunnel","metro"]],
	"Park":["leaves","abe88d","94c8a2",["sakura","hut","sakura","sakura","kiosk"]],
	"Water":["canal","5eeaff","699abd",["freezer","plant","grid","freezer"]],
	"Market":["awning","ff9870","db97ad",["market","ramen","kiosk","boutique","grocery"]],
	"Scrapyard":["freight","ffb15b","ae766f",["salvage","repair","garage","salvage"]],
	"Refinery":["pipes","ff6539","b77962",["plant","factory","grid","plant"]],
	"Cold Storage":["canal","9cefff","76a5cf",["freezer","garage","freezer","grid"]],
	"Data Center":["pixels","ac87ff","767cd4",["relay","office","grid","hq"]],
	"Botanical Lab":["leaves","99ff75","6ab698",["clinic","hut","pharmacy","museum"]],
	"Observatory":["runway","93aaff","8273cc",["relay","tower","museum","relay"]],
	"alley":["pipes","ff739a","856eaa",["repair","garage","flats","salvage"]],
	"concrete":["freight","ffb878","949eb5",["garage","office","parking","garage"]],
	"catwalk":["coils","ffe38d","9489a9",["grid","factory","tower","factory"]],
	"rooms":["windows","df97ff","937eaf",["flats","garage","corner_flats","repair"]],
	"landmarks":["marquee","ffe29a","889ada",["office","museum","hq","bank"]],
	"spill":["canal","98ff63","799e86",["plant","freezer","factory","plant"]],
	"broadcast":["pixels","d086ff","918be0",["relay","tower","server","relay"]],
	"concert":["marquee","ffe4c9","be8abd",["museum","hotel","museum","office"]],
	"sakura":["lanterns","ff9aab","ffb8c4",["sakura","ramen","noodles","sakura","hut","sakura"]],
	"meat":["pipes","ff9349","ffb495",["factory","plant","factory","plant","freezer","factory"]],
	"net":["pixels","72ffed","92c4ff",["server","relay","grid","server","relay","server"]],
	"club":["sound","ff3894","e0a4ff",["hotel","bar","club","arcade","club","bar"]],
	"growth":["leaves","dafa5a","9ada9f",["plant","sakura","hut","sakura","plant","sakura"]],
	"sky":["runway","7beaff","ffdfb0",["tower","metro","garage","tower","parking","metro"]],
	"zero":["pixels","ebeeff","b5c5d9",["hq","office","tower","grid","office","hq"]],
}
const FLOORS := {"street":"Street","yard":"Warehouse","roof":"Rooftop","district":"Market"}
const BOSSES := {
	"sold_out":"Market","rummage":"Warehouse","crescendo":"concert","toxolotl":"spill",
	"pinch":"Casino","madame_static":"broadcast","rampage":"Factory","prism":"Nightclub","rgb01":"Rooftop"
}
const DISTRICTS := ["sakura","meat","net","club","growth","sky","zero"]
var theme: String
var accent: Color
var shade: Color
var motif: String
var rear: bool
var direction: int
var slots: int
var towers := []
var axis: Vector2


static func style(cell: Dictionary) -> String:
	var id: String = cell.get("id","")
	if id.begins_with("hidden/"):
		return id.trim_prefix("hidden/")
	if cell.has("boss"): return BOSSES[cell.boss]
	var location: String = cell.get("location","")
	if location!="Street" and THEMES.has(location): return location
	if cell.get("kind") in ["Corridor","Intersection"]: return "Street"
	var floor_type: String = cell.get("theme","street")
	return FLOORS.get(floor_type,floor_type if THEMES.has(floor_type) else "Street")


func build(key: String, side: int, corners: PackedVector2Array, lift: float, venue: String, district_color := Color.TRANSPARENT):
	theme = key
	var palette: Array = THEMES[key]
	motif = palette[0]
	accent = district_color if district_color.a>0. else Color(palette[1])
	shade = Color(palette[2])
	z_as_relative = false
	z_index = -11
	rear = side in [0,3]
	direction = 1 if side in [0,1] else -1
	position = corners[0 if rear else 2]
	var edge := corners[1 if direction>0 else 3]-position
	axis = edge/absf(edge.x)
	slots = roundi(absf(edge.x)/W)
	if not rear:
		# The retaining wall of an elevated block fills the space above this.
		position.y += lift
		return
	var count := roundi(slots/1.5)
	var pitch := slots*W/count
	var row: Array = palette[3]
	var ordinal := 0
	for i in count:
		var index := (i+(row.size()/2 if direction>0 else 0))%row.size()
		var building: Node2D
		if row[index]=="sakura":
			# Organic cover stays upright. Hide the planter behind the railing.
			building = Art.sprite("sakura",pitch*1.79,Vector2(.5,.89))
			building.position = axis*((i+.5)*pitch)-Vector2(0,35)
			building.modulate = shade
		else:
			building = Building.new()
			building.setup(axis,i*pitch,pitch,i,row[index],shade,accent,venue,ordinal)
			ordinal += 1
		add_child(building)
		towers.append([building,building.position])
	# A continuous course in front of the buildings hides sprite cutouts.
	var sill := Node2D.new()
	add_child(sill)
	sill.draw.connect(_sill.bind(sill))


func _draw():
	draw_set_transform_matrix(Transform2D(axis,Vector2.DOWN,Vector2.ZERO))
	var length := W*slots
	if rear:
		draw_rect(Rect2(0,-165,length,166),INK.lerp(shade,.12))
		return
	# Below the player-facing lip, leave the floor and all actors unobscured.
	draw_rect(Rect2(0,0,length,143),INK)
	draw_rect(Rect2(0,16,length,110),INK.lerp(shade,.16))
	for i in slots:
		draw_set_transform_matrix(Transform2D(axis,Vector2.DOWN,axis*W*i+Vector2(0,23)))
		_panel(self,i,true)


func _sill(c: Node2D):
	var basis := Transform2D(axis,Vector2.DOWN,Vector2.ZERO)
	c.draw_set_transform_matrix(basis)
	var custom := theme in DISTRICTS
	var depth := 32. if custom else 91.
	c.draw_rect(Rect2(0,-depth,slots*W,depth),INK.lerp(shade,.16))
	c.draw_line(Vector2(0,-depth),Vector2(slots*W,-depth),INK,9)
	c.draw_line(Vector2(0,-depth),Vector2(slots*W,-depth),Color(accent,.62),3,true)
	for i in slots:
		c.draw_set_transform_matrix(basis.translated_local(Vector2(i*W,-depth)))
		if custom:
			c.draw_rect(Rect2(6,5,W-12,21),INK)
			c.draw_rect(Rect2(20,11,34,4),Color(accent,.7))
		else:
			_panel(c,i,false)


func _panel(c: Node2D, i: int, front: bool):
	var metal := INK.lerp(shade,.36)
	var lit := accent.darkened(.25 if front else .05)
	c.draw_rect(Rect2(4,4,W-8,81),INK)
	c.draw_rect(Rect2(8,8,W-16,73),INK.lerp(shade,.1))
	c.draw_line(Vector2(0,0),Vector2(0,91),metal,4)
	for y in [12,76]: c.draw_circle(Vector2(0,y),3,INK)
	match motif:
		"leaves":
			for j in 7:
				var root := Vector2(10+j*22,0 if front else 88)
				var d := 1 if front else -1
				var tip := root+Vector2(sin(i+j)*13,d*(57+(i*5+j*37)%64))
				c.draw_line(root,tip,Color("337165"),4)
				for k in 4:
					var p := root.lerp(tip,.32+k*.22)
					var v := Vector2(20 if k%2 else -20,15*d)
					c.draw_colored_polygon([p,p+v*.5+Vector2(0,-10),p+v,p+v*.6+Vector2(0,8)],Color("3c9569") if (j+k)%3 else Color("81c861"))
				if j%4==1: c.draw_circle(tip,4,lit)
		"pipes","coils":
			for y in [27,60]:
				c.draw_rect(Rect2(0,y-12,W,24),metal)
				c.draw_rect(Rect2(0,y-7,W,4),shade)
				c.draw_rect(Rect2(0,y+6,W,6),Color(INK,.55))
			c.draw_rect(Rect2(55,3,44,82),INK)
			c.draw_rect(Rect2(60,7,34,74),metal)
			for k in 5:
				c.draw_rect(Rect2(65,14+k*13,24,6),lit if motif=="coils" or k==1 else INK)
		"clinic":
			for x in [14,101]:
				for j in 4: c.draw_rect(Rect2(x,20+13*j,39,6),metal)
			c.draw_rect(Rect2(69,18,16,53),lit)
			c.draw_rect(Rect2(55,36,44,17),lit)
		"awning","lanterns":
			for k in 7:
				var x := 10+19*k
				var dye := lit if k%2==0 else Color("913656")
				if motif=="awning":
					c.draw_rect(Rect2(x,11,19,32),dye)
					c.draw_circle(Vector2(x+9,42),9,dye)
					c.draw_rect(Rect2(x,56,17,16),Color(lit,.4))
				elif k%2==1:
					c.draw_rect(Rect2(x+8,0,3,22),metal)
					c.draw_circle(Vector2(x+9,42),18,Color("cf4466"))
					c.draw_rect(Rect2(x,24,18,34),lit)
					c.draw_line(Vector2(x+9,59),Vector2(x+9,74),lit,3)
		"canal":
			for j in 9:
				c.draw_rect(Rect2(15+j*14,14,6,42),metal)
			for k in 3:
				for j in 7:
					var x := j*22
					c.draw_line(Vector2(x,65+k*11+5*sin(x*TAU/W+k)),Vector2(x+22,65+k*11+5*sin((x+22)*TAU/W+k)),Color(lit,.8-k*.21),5,true)
		"freight","runway","rail":
			for y in [16,67]:
				c.draw_rect(Rect2(0,y,W,7),metal)
				c.draw_rect(Rect2(0,y,W,2),shade)
			if motif=="rail":
				for j in 3: c.draw_rect(Rect2(12+j*47,31,38,27),Color(lit,.72 if (i+j)%3 else .2))
			elif motif=="runway":
				c.draw_line(Vector2(0,45),Vector2(W,45),metal,5)
				c.draw_circle(Vector2(77,45),20,Color(lit,.24))
				c.draw_circle(Vector2(77,45),10,lit)
			else:
				for j in 5:
					var x := 11+j*25
					c.draw_colored_polygon([Vector2(x,60),Vector2(x+17,29),Vector2(x+30,29),Vector2(x+13,60)],lit)
		"sound","pixels":
			for j in 8:
				for k in 4:
					var on := k<2+roundi(1.7*sin((i*8+j)*.7)) if motif=="sound" else (j*3+i+k*7)%5<2
					var hue := lit.lerp(Color("7884ff"),k*.24)
					c.draw_rect(Rect2(13+j*16,61-k*16,12,12),hue if on else metal)
		"marquee":
			for j in 9:
				for y in [15,73]: c.draw_circle(Vector2(13+16*j,y),4,lit)
			for j in 3:
				var p := Vector2(35+j*42,44)
				c.draw_polyline([p+Vector2.UP*17,p+Vector2.RIGHT*13,p+Vector2.DOWN*17,p+Vector2.LEFT*13,p+Vector2.UP*17],lit if j==1 else metal,5,true)
		"windows":
			for j in 5:
				var x := 15+j*26
				c.draw_rect(Rect2(x,16,20,54),metal)
				for k in 2:
					var on := (j*7+i+k)%5<2
					c.draw_rect(Rect2(x+2,19+k*25,16,21),Color(lit,.81) if on else INK)
			c.draw_line(Vector2(0,55),Vector2(W,55),INK,6)
