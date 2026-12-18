extends RefCounted
## Hand-placed on the 9x9 arena grid. Keep objectives and the arrival lane open.
const Tile = preload("res://scripts/map/terrain_tile.gd")
const PATCHES := {
	# Bait a charge across the hot strips without closing the centre lane.
	"rampage":{"heat":[Vector2i(3,4),Vector2i(3,5),Vector2i(4,3),Vector2i(5,3)]},
	"prism":{"ice":[Vector2i(2,6),Vector2i(3,6),Vector2i(6,2),Vector2i(6,3)]},
	"rgb01":{"flux":[Vector2i(2,5),Vector2i(6,5)]},
	"toxolotl":{"slime":[Vector2i(1,3),Vector2i(1,4),Vector2i(7,4),Vector2i(7,5)]},
	"crescendo":{"glass":[Vector2i(1,4),Vector2i(7,4)]},
	"pinch":{"belt":[Vector2i(2,3),Vector2i(2,4),Vector2i(2,5),Vector2i(6,3),Vector2i(6,4),Vector2i(6,5)]},
	# Each live plate conducts out one tile. Leave a dry line between the relays.
	"madame_static":{"shock":[Vector2i(2,4),Vector2i(6,4),Vector2i(4,2),Vector2i(4,6)],
		"water":[Vector2i(2,3),Vector2i(6,5)]},
	# Two separate fires, with gaps to reach the lids even while both burn.
	"rummage":{"oil":[Vector2i(3,4),Vector2i(3,5),Vector2i(5,3),Vector2i(5,4)],
		"slime":[Vector2i(2,2),Vector2i(2,6),Vector2i(6,2),Vector2i(6,6),Vector2i(3,6),Vector2i(5,2)]},
	"sold_out":{"ice":[Vector2i(2,3),Vector2i(2,4),Vector2i(6,4),Vector2i(6,5)]},
}


static func floor_tiles(id: String) -> Dictionary:
	var tiles := {}
	for kind in PATCHES.get(id,{}):
		for key in PATCHES[id][kind]:
			var tile := Tile.create(key,kind)
			if kind=="belt":
				tile.axis = Vector2i.DOWN if key.x==2 else Vector2i.UP
			elif kind=="glass" and key.x>4:
				tile.axis = Vector2i.DOWN
			elif kind=="water" and id=="madame_static":
				tile.wired = true
			tiles[key] = tile
	return tiles


static func lamp(kind: String, x: float, y: float, hue: String, deck := false, mirror := false) -> Array:
	return [kind,x,y,0,mirror,int(deck),{"hue":hue}]


static func lamps(id: String) -> Array:
	match id:
		"rampage":
			return [lamp("Glasshouse",.75,6.75,"pink",true),lamp("Turntable",6.75,.75,"orange",true),
				lamp("Step Sequence",6.75,2.75,"pink",true),lamp("Night Watch",.35,4.6,"orange"),
				lamp("Fireflies",4.5,.25,"red")]
		"prism":
			return [lamp("Turntable",.6,2.35,"purple",true),lamp("Turntable",5.95,.6,"blue",true),
				lamp("Step Sequence",2.1,2.35,"pink",true),lamp("Dance Floor",1.95,6.9,"red"),
				lamp("Switchback",7,1.8,"purple"),lamp("Fireflies",4.15,6.95,"blue")]
		"rgb01":
			return [lamp("Relay Bridge",3.5,.75,"green",true),lamp("Underpass",4.35,.75,"blue"),
				lamp("Glasshouse",1,.75,"red",true),lamp("Step Sequence",6,2.75,"pink",true),
				lamp("Eclipse",.75,6.9,"pink"),lamp("Switchback",7.9,3.65,"blue")]
		"toxolotl":
			return [lamp("Skyrail",2,2,"pink",true),lamp("Relay Bridge",6,5,"green",true),
				lamp("High Tide",4,.1,"blue"),lamp("Fireflies",.45,4,"pink")]
		"crescendo":
			return [lamp("Equalizer",-.25,4,"purple"),lamp("Sakura",6.25,.4,"pink"),
				lamp("Night Watch",1,7.5,"pink")]
		"pinch":
			return [lamp("Corner Pocket",-.2,-.2,"orange"),lamp("Tollgate",3.05,6.9,"pink"),
				lamp("Crossroads",6.6,2.5,"blue")]
		"madame_static":
			return [lamp("Light Fins",-.24,4,"purple"),lamp("Horizon",4,-.2,"blue"),
				lamp("Switchback",1,6.8,"pink"),lamp("Fireflies",7.6,2.1,"pink")]
		"rummage":
			return [lamp("Fireflies",.2,3.7,"green"),lamp("Night Watch",1.75,7.5,"pink"),
				lamp("Sunburst",7.7,.35,"orange")]
		"sold_out":
			return [lamp("Sakura",.45,7.45,"pink"),lamp("Night Watch",7.55,.5,"blue",false,true),
				lamp("Fireflies",1.4,4.2,"red")]
		"zero":
			return [lamp("Crossroads",.3,4,"blue"),lamp("Switchback",4,.3,"blue"),
				lamp("Eclipse",2,6.6,"pink")]
	return []
