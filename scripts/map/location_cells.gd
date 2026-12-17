extends RefCounted
## Rows run along the two floor axes. Keep ramps, light slots and the scheduled
## station from the structural template, even on elevated district streets.
const TILES := {
	"s":"steel", "g":"grille", "m":"metal", "f":"freight", "h":"hatched",
	"a":"arrow", "d":"drain", "v":"vents", "b":"blue", "p":"pink",
	"r":"rain", "n":"neon", "q":"squares", "w":"marble", "t":"roof",
	"o":"plaza", "l":"brass", "x":"plate", "j":"junction", "c":"crack",
}
const SPECS := {
	"Scrapyard":{
		"theme":"yard", "surface":"belt",
		"rows":["ffhshff","fshashf","gsgsgsg","gggjggg","gsgsgsg","cshashc","schshcs"],
		"front":["crusher",268], "cover":["scrap",.85,5.25,227], "barrel":["drum",1.9,5.45],
	},
	"Refinery":{
		"theme":"catwalk", "surface":"oil",
		"rows":["vsmgmsv","shhghhs","mhdgdhm","gggxggg","mhdgdhm","shhghhs","vsmgmsv"],
		"front":["generator",248], "cover":["kit:power",5.6,4.45,1], "barrel":["fuel",.6,5.6],
	},
	"Cold Storage":{
		"theme":"concrete", "surface":"ice",
		"rows":["vvmbmvv","xxmbmxx","bbbrbbb","rrrjrrr","bbbrbbb","xxmbmxx","vvmbmvv"],
		"front":["kit:chill",0], "cover":["kit:cooler",1.15,5.55,0], "barrel":["frost",5.35,4.35],
	},
	"Data Center":{
		"theme":"rooms", "surface":"shock",
		"rows":["xnxgxnx","xnnnxnx","xxxnxnx","gnnpnng","xnxnxxx","xnxnnnx","xnxgxnx"],
		"front":["server",233], "cover":["cabinet",.65,5.15,173], "barrel":["fire",5.8,4.25],
	},
	"Botanical Lab":{
		"theme":"district", "surface":"slime",
		"rows":["wqqdqqw","qppoppq","qpwwwpq","dowowod","qpwwwpq","qppoppq","wqqdqqw"],
		"front":["clinic",250], "cover":["sakura",1.05,5.45,285], "barrel":["chemical",5.2,4.35],
	},
	"Observatory":{
		"theme":"roof", "surface":"gravity",
		"rows":["ttblbtt","tbtttbt","btolotb","ltlxltl","btolotb","tbtttbt","ttblbtt"],
		"front":["kit:solar",1], "cover":["dish",.8,5.45,224], "barrel":["toxic",1.95,5.6],
	},
}


static func prop(key: String, x: float, y: float, size: int) -> Array:
	if key.begins_with("kit:"):
		return [key,x,y,1,size]
	return ["city:"+key,x,y,size,Vector2.ONE*(size/285.),Vector2(.5,.86)]


static func dress(cell: Dictionary, piece: Dictionary):
	var spec: Dictionary = SPECS[piece.location]
	cell.name = piece.location
	cell.special = {}
	cell.turns = {}
	for y in spec.rows.size():
		var row: String = spec.rows[y]
		for x in row.length():
			var tile := Vector2i(x,y)
			cell.special[tile] = TILES[row[x]]
			if absi(y-3)<absi(x-3):
				cell.turns[tile] = 1
			elif row[x]=="a" and y>3:
				cell.turns[tile] = 2
	var slot: int = cell.station_slot
	if not piece.has("station"):
		cell.props[slot] = prop(spec.front[0],5,1,spec.front[1])
	var cover: Array = spec.cover
	cell.props[slot+1] = prop(cover[0],cover[1],cover[2],cover[3])
	var tank: Array = spec.barrel
	cell.props.append(prop(tank[0],tank[1],tank[2],86))
