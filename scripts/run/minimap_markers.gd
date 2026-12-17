extends RefCounted
## Screen-space placement for the HUD only. Keep the original world positions
## and complete marker list for inspection and routing on the city map.
const Art = preload("res://scripts/run/city_symbols.gd")


static func priority(m: Dictionary) -> int:
	if m.get("primary",false) or m.kind in ["rival","boss","chest","exit"]:
		return 0
	if m.kind in ["objective","pin"] or m.get("event",false):
		return 1
	if Art.hostile(m.kind):
		return 2 if m.kind=="elite" else 3
	if m.kind in ["hazard","secret","district","supply"]:
		return 4
	return 6 if m.kind=="loot" else 5


static func free_at(at: Vector2, radius: float, used: Array) -> bool:
	for circle in used:
		var span: float = radius+circle.radius
		if at.distance_squared_to(circle.point)<span*span:
			return false
	return true


static func arrange(map) -> Array:
	var here: Vector2 = map.project(map.actor.global_position,map.actor.height)
	var inset: Rect2 = map.CLIP.grow(-16.)
	var dense: bool = map.dense_city()
	var nearby: float = map.CB.TILE_W*map.CB.CellDB.Network.SIZE*2.4
	var used := [{"point":here,"radius":14.}]
	var buckets := [[],[],[],[],[],[],[]]
	for pin in map.pins:
		buckets[1].append(Art.mark("pin",pin.pos,pin.lift,"Waypoint"))
	for m in map.marks:
		# Distant drops stay discoverable on the atlas. A pile across town
		# should not compete with local pickups for space on the HUD.
		if dense and m.kind=="loot" and map.actor.global_position.distance_squared_to(m.pos)>nearby*nearby:
			continue
		buckets[priority(m)].append(m)
	var result := []
	for rank in buckets.size():
		for m in buckets[rank]:
			var pos: Vector2 = map.project(m.pos,m.lift)
			var dir := here.direction_to(pos)
			var outside := not inset.has_point(pos)
			if outside:
				if rank>3:
					continue
				pos = map.edge(here,dir,inset)
			var dot: bool = m.has("scrap") or (dense and (rank==3 or m.kind in ["loot","hole","station"]))
			var radius := 12. if rank==0 else (6. if dot else 9.)
			var at := pos
			if not free_at(at,radius,used):
				# Keep key targets visible, including when they share a bearing
				# on the rim or stand directly on top of the player.
				var local: bool = here.distance_to(pos)<24. and rank<6 and (rank<=3 or not dense or map.factor>1.)
				if rank>1 and not local:
					continue
				var away := dir if dir!=Vector2.ZERO else Vector2.UP
				var anchor := here if here.distance_to(pos)<14.+radius else pos
				var found := false
				for step in [0,1,-1,2,-2,3,-3,4]:
					var candidate := (anchor+away.rotated(step*PI/4.)*27.).clamp(inset.position,inset.end)
					if free_at(candidate,radius,used):
						at = candidate
						found = true
						break
				if not found and rank>1:
					continue
				if rank<=1:
					used.append({"point":pos,"radius":10.})
			used.append({"point":at,"radius":radius})
			result.append({"mark":m,"at":at,"pos":pos,"dir":dir,"outside":outside,"dot":dot})
	result.reverse()
	return result
