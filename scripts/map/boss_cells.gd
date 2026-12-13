extends RefCounted
## Self-contained arenas. Never pass these through the seven-tile run layout.
const SIZE := Vector2i(9,9)
const SPECS := {
	"rampage": ["Rampage", "Breaker Yard", "yard", Vector2(2.65,2.65)],
	"prism": ["DJ Prism", "Afterimage", "district", Vector2(3.25,3.25)],
	"rgb01": ["RGB-01", "Spectrum Heliport", "roof", Vector2(3.7,3.7)],
}
const RIGS := {
	"rampage": preload("res://scenes/characters/rampage.tscn"),
	"prism": preload("res://scenes/characters/prism.tscn"),
	"rgb01": preload("res://scenes/characters/rgb01.tscn"),
}


static func make(id: String) -> Dictionary:
	var spec: Array = SPECS[id]
	var cell := {"id":"boss/"+id, "name":spec[0]+" — "+spec[1], "theme":spec[2],
		"boss":id, "boss_spot":spec[3], "spot":Vector2(7,7), "size":SIZE,
		"shape":"boss", "focus":"centre", "special":{}, "turns":{}, "props":[]}
	for x in SIZE.x:
		for y in SIZE.y:
			var p := Vector2i(x,y)
			var d := (p-Vector2i(4,4)).abs()
			match id:
				"rampage":
					cell.special[p] = "grille" if d.x == 3 or d.y == 3 else ("metal" if d.x*d.y == 0 else "steel")
				"prism":
					cell.special[p] = "rain" if d.x+d.y <= 4 else "marble"
				"rgb01":
					cell.special[p] = "roof" if d.x+d.y < 5 else ("vents" if d.x == 4 or d.y == 4 else "tar")
	match id:
		"rampage":
			# Two loading docks flank a long unobstructed charging lane.
			cell.props = [
				["rise:plaza2",.75,6.75,1,0], ["rise:ramp2",2.75,6.75,1,3],
				["rise:plaza2",6.75,.75,1,1], ["rise:ramp2",6.75,2.75,1,0],
				["Flood",.35,7.2,0,false,2], ["Flood",7.2,.35,0,true,2],
				["kit:cargo",.6,1.95,1,1], ["kit:cargo",1.95,.6,1,0],
				["kit:power",.55,.55,1,0], ["Pylon",.65,3.9,0,false], ["Pylon",3.9,.65,0,true],
				["kit:divider",4.95,7.75,1,0], ["kit:divider",7.75,4.95,1,1],
				["kit:case",4.8,6.15,1,0], ["kit:case",6.15,4.8,1,1],
				["FloorLight",6.15,8,0,true], ["FloorLight",8,6.15,0,false]]
		"prism":
			# Twin balconies step down to the unobstructed dance floor.
			cell.props = [
				["rise:market1",.6,4,1,0], ["rise:steps1",2.1,4,1,3],
				["rise:market1",4,.6,1,1], ["rise:steps1",4,2.1,1,0],
				["Spot",.4,3.1,0,false,1], ["Spot",3.1,.4,0,true,1],
				["Arc",.4,5,0,false,1], ["Arc",5,.4,0,true,1],
				["kit:stall",.35,.1,1,0], ["kit:power",.1,1.3,1,0], ["kit:power",1.8,.1,1,1],
				["kit:booth",.7,7.3,1,0], ["kit:booth",7.3,.7,1,1],
				["Halo",1.75,7,0,false], ["Halo",7,1.75,0,true],
				["kit:bench",3.5,7.85,1,0], ["kit:bench",7.85,3.5,1,1],
				["FloorLight",5.75,7.9,0,false], ["FloorLight",7.9,5.75,0,true]]
		"rgb01":
			# Raised maintenance crossing along the back with two ways up.
			cell.props = [
				["rise:block2",1,.75,1,0], ["rise:walk2",3.5,.75,1,1,true],
				["rise:block2",6,.75,1,0], ["rise:stairs2",1,2.75,1,0],
				["rise:stairs2",6,2.75,1,0],
				["Pylon",.55,.5,0,false,2], ["Pylon",6.45,.5,0,true,2],
				["Pylon",7.75,4.55,0,true], ["Pylon",4.55,7.75,0,false], ["Pylon",.6,6.8,0,false],
				["kit:cooler",.55,5.35,1,1], ["kit:cooler",2.15,7.7,1,0],
				["kit:vent",7.7,2.1,1,0], ["kit:vent",7.7,6.05,1,0]]
	return cell


static func preview(cell: Dictionary, built: Node2D) -> Node2D:
	var rig: Node2D = RIGS[cell.boss].instantiate()
	rig.position = built.get_node("BossStart").position
	built.add_child(rig)
	return rig
