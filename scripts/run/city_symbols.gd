extends RefCounted
const Stations = preload("res://scripts/run/station_db.gd")
const INK := Color("0a0919")
const STEP := preload("res://scripts/map/elevation.gd").STEP
const COLORS := {"enemy":"ff5267","elite":"ff993e","boss":"ff365e","rival":"ff70cd",
	"loot":"98f792","shop":"53e7dc","station":"ffce60","subway":"ffce60","hole":"fc9843",
	"landmark":"ffce60","mutation":"d7a1ff","hazard":"ff603b","district":"d59aff","secret":"e296ff",
	"objective":"fff083","exit":"57ffe1","chest":"ffd552","supply":"52ffc2","pin":"ff64c4"}
const GLYPH := {"loot":"+","shop":"$","station":"M","subway":"M","hazard":"!",
	"district":"D","secret":"?","supply":"+","objective":"!"}


static func mark(kind: String,pos: Vector2,lift: float,name: String) -> Dictionary:
	return {"kind":kind,"pos":pos,"lift":lift,"name":name}


# Positions and labels are immutable for a layout. A station has two
# possible labels and a spent machine drops out of the live selection.
static func permanent(d) -> Dictionary:
	var out := []
	var terrain = d.terrain
	for t in terrain.tiles.values():
		if t.kind in ["clinic","garden"] and not t.has("reaction"):
			out.append(mark("supply",terrain.world_center(t.key),t.lift,"Healing station" if t.kind=="clinic" else "Regenerative garden"))
			out[-1].surface = t.kind
	var cache := {"fixed":out, "stations":[], "machines":[]}
	if not d.arena:
		var field = d.terrain
		for station in d.routes.stations:
			cache.stations.append([station,
				mark("station",station.pos,station.lift,"M%02d  /  Unvisited" % station.id),
				mark("subway",station.pos,station.lift,"M%02d  /  Connected" % station.id)])
		if field.holes.size()>1:
			for key in field.holes:
				out.append(mark("hole",field.center(key),field.tiles[key].lift,"Manhole"))
				out[-1].surface = "hole"
		for grid in d.layout.pieces:
			var piece: Dictionary = d.layout.pieces[grid]
			if piece.get("kind")=="Landmark":
				out.append(mark("landmark",field.center(grid*7)+d.CellBuilder.tile_pos(1.2,1.2),piece.base_level*STEP,"Star Arcade"))
		for m in d.stations.machines:
			if is_instance_valid(m):
				var station := Stations.info(m.get_meta("station"))
				var shop := mark("shop",m.global_position,m.get_meta("floor_lift",0.),station[0])
				shop.description = station[4]
				cache.machines.append([m,shop])
	return cache


static func collect(d, cache := {}) -> Array:
	if cache.is_empty():
		cache = permanent(d)
	var out: Array = cache.fixed.duplicate()
	for pair in cache.stations:
		out.append(pair[2] if pair[0].visited else pair[1])
	for pair in cache.machines:
		if is_instance_valid(pair[0]) and not pair[0].get_meta("spent",false):
			out.append(pair[1])
	var terrain = d.terrain
	var now: float = terrain.clock
	var phase := fmod(now,terrain.Tile.PERIOD)
	var warning: bool = phase>=terrain.Tile.WARNING and phase<terrain.Tile.LIVE
	for t in terrain.tiles.values():
		var label: String
		if t.charge > now:
			label = "Live current"
		elif t.has("reaction"):
			label = terrain.Reactions.LABELS[t.reaction]
		elif t.burn > now:
			label = "Burning oil"
		elif warning and terrain.Tile.warning(t,now):
			label = "Power warning"
		elif t.heat > .4:
			label = "Hot metal"
		else:
			continue
		out.append(mark("hazard",terrain.world_center(t.key),t.lift,label))
		if t.get("reaction") in ["bloom","pulse"]: out[-1].kind = "supply"
		out[-1].surface = t.kind
	if not d.arena:
		if d.get("mutations") and d.mutations.live:
			for z in d.mutations.zones.values():
				out.append(mark("mutation",z.center,z.lift,d.mutations.Rules.DATA[z.id][0]))
				out[-1].description = "Cleared" if z.paid else d.mutations.Rules.DATA[z.id][2]
				for link in z.links: out[-1].description += "  /  "+d.mutations.Rules.LINKS[link][0]
		for room in d.secrets.rooms:
			if room.spent or room.markers.is_empty():
				continue
			var door = room.markers[0]
			if not is_instance_valid(door):
				continue
			if room.get("district",false):
				out.append(mark("district",door.global_position,door.lift,room.data[0]+(" (locked)" if not room.open else "")))
				for clue in room.markers:
					if clue!=door and not clue.taken and clue.seen:
						out.append(mark("objective",clue.global_position,clue.lift,clue.role.capitalize()))
			elif door.seen:
				out.append(mark("secret",door.global_position,door.lift,room.data[0]))
		if d.events.active=="storm" and (d.events.countdown<=d.events.WARNING or d.events.flash>0):
			out.append(mark("hazard",d.events.point,d.events.lift,"Lightning strike"))
		if d.events.supply_available:
			var market: bool = d.events.active=="market"
			out.append(mark("shop" if market else "supply",d.events.point,d.events.lift,"Black Market" if market else "Supply drop"))
			out[-1].event = true
		if d.stations.encounter!="" and is_instance_valid(d.stations.zone):
			var zone = d.stations.zone
			out.append(mark("objective",zone.global_position,zone.get_meta("floor_lift",0.),"Hold the zone"))
	elif d.districts.active!="" and is_instance_valid(d.districts.field):
		var field = d.districts.field
		field.event.markers(field,out)
		match d.districts.active:
			"sky":
				for i in (0 if field.event.relief>0. else 6):
					out.append(mark("hazard",field.to_global(field._car(i)),0.,"Traffic"))
				out.append(mark("objective",field.to_global(field.target()),0.,"Next checkpoint"))
			"growth":
				for i in (0 if field.event.relief>0. else 5):
					out.append(mark("hazard",field.to_global(field._pool(i)),0.,"Toxic pool"))
			"club":
				out.append(mark("hazard",field.to_global(field.lock),0.,"Laser crossing"))
	var arena_shape: PackedVector2Array = d.CellBuilder.outline(d.CellDB.BossCells.SIZE)
	for drop in d.get_tree().get_nodes_in_group("loose_pickup"):
		if drop.is_queued_for_deletion() or not drop.is_visible_in_tree() or (drop.get("_away")!=null and drop._away>0):
			continue
		var in_arena := Geometry2D.is_point_in_polygon(drop.global_position-d.ARENA_ORIGIN,arena_shape)
		if (d.arena!=null)!=in_arena:
			continue
		if drop.is_in_group("train_cargo"):
			out.append(mark("chest",drop.global_position,drop.lift,"Train cargo  ·  15 Scrap"))
		elif drop.is_in_group("scrap_stack"):
			var stack := mark("loot",drop.global_position,drop.lift,"%d Scrap" % drop.value)
			stack.scrap = drop.value
			out.append(stack)
		else:
			out.append(mark("loot",drop.global_position,drop.lift,drop.kind.capitalize() if drop.get("kind")!=null else "Pickup"))
	var player_pos: Vector2 = d._player().global_position
	var priority := {}
	var near := INF
	for foe in d.get_tree().get_nodes_in_group("npc"):
		if foe.dead or foe.get("steam_hidden")==true or foe.get("_hidden")==true or foe.get("_hijacked")==true:
			continue
		var kind := "enemy"
		if foe.get("boss_id")!=null or (d.events.active=="gridlock" and foe==d.events.vehicle):
			kind = "boss"
		elif foe.is_in_group("corrupted_rival"):
			kind = "rival"
		elif foe.get("is_elite")==true or foe.get_meta("extra_elite",false):
			kind = "elite"
		var target := mark(kind,foe.global_position,foe.height,foe.display_name if foe==d.events.vehicle else kind.capitalize())
		out.append(target)
		var distance: float = player_pos.distance_squared_to(foe.global_position)
		if kind=="boss" or (distance<near and foe in d.alive):
			priority = target
			near = -1. if kind=="boss" else distance
	if priority and d.phase==d.Phase.FIGHT and not out.any(func(m): return m.kind=="objective"):
		priority.primary = true
	if is_instance_valid(d.chest) and not d.chest._opened:
		out.append(mark("exit" if d.chest.exit_only else "chest",d.chest.global_position,d.chest.lift,"Continue" if d.chest.exit_only else "Unopened chest"))
	return out


static func hostile(kind: String) -> bool:
	return kind in ["enemy","elite","boss","rival"]


static func objective(c: CanvasItem,point: Vector2,radius: float):
	for i in 4:
		var angle := i*PI*.5
		c.draw_arc(point,radius,angle-.43,angle+.43,10,INK,5,true)
		c.draw_arc(point,radius,angle-.43,angle+.43,10,Color("ffed89"),2,true)


static func icon(c: CanvasItem, p: Vector2, kind: String, large := false, above := 0):
	var tint := Color(COLORS[kind])
	var r := 9. if large else 6.
	var up := Vector2.UP*r
	var right := Vector2.RIGHT*r
	if hostile(kind):
		if kind=="enemy":
			c.draw_circle(p,r*.84+1.7,INK)
			c.draw_circle(p,r*.78,tint)
		elif kind=="boss":
			var crown := PackedVector2Array([p-right*1.5+up,p-right*.65,p+up*1.4,p+right*.65,p+right*1.5+up,p+right-up,p-right-up,p-right*1.5+up])
			c.draw_polyline(crown,INK,4,true)
			c.draw_colored_polygon(crown.slice(0,7),tint)
		else:
			var diamond := PackedVector2Array([p+up*1.3,p+right*1.2,p-up*1.3,p-right*1.2,p+up*1.3])
			c.draw_polyline(diamond,INK,4,true)
			c.draw_colored_polygon(diamond.slice(0,4),tint)
			c.draw_circle(p,2,INK)
		if above!=0:
			var tip := p+up*above*2.1
			var angle := PackedVector2Array([tip-right*.75-up*above*.65,tip,tip+right*.75-up*above*.65])
			c.draw_polyline(angle,INK,5,true)
			c.draw_polyline(angle,Color.WHITE,2,true)
		return
	c.draw_circle(p,r+2,INK)
	match kind:
		"mutation":
			for i in 3:
				var arm := right.rotated(i*PI/3.)
				c.draw_line(p-arm,p+arm,tint,2.,true)
		"landmark":
			var star := PackedVector2Array()
			for i in 10:
				star.append(p+up.rotated(i*PI/5.)*(1.35 if i%2==0 else .58))
			c.draw_colored_polygon(star,tint)
		"exit":
			for step in [-.5,.5]:
				var mid: Vector2 = p+up*step
				c.draw_polyline([mid-right,mid+up*.6,mid+right],tint,2.,true)
		"chest":
			c.draw_rect(Rect2(p-Vector2(r,r*.8),Vector2(2*r,1.6*r)),tint)
			c.draw_line(p-right,p+right,INK,2.)
			c.draw_rect(Rect2(p-Vector2(1.5,1),Vector2(3,4)),INK)
		"hole","station":
			c.draw_circle(p,r,tint,false,2,true)
			if kind=="station":
				c.draw_rect(Rect2(p-Vector2.ONE*r,Vector2.ONE*2*r),tint,false,1.)
		"pin":
			c.draw_colored_polygon([p+up,p+right,p-up*1.6,p-right],tint)
			c.draw_circle(p,r*.4,INK)
		_:
			c.draw_circle(p,r,tint)
			c.draw_string(ThemeDB.fallback_font,p+Vector2(-12,r*.61),GLYPH[kind],HORIZONTAL_ALIGNMENT_CENTER,24,14 if large else 11,INK)


static func player(c: CanvasItem,p: Vector2,dir: Vector2):
	var side := dir.orthogonal()
	c.draw_circle(p,12,INK)
	c.draw_colored_polygon([p+dir*13,p-dir*8+side*8,p-dir*4,p-dir*8-side*8],Color.WHITE)
	c.draw_circle(p,3,Color("ff579f"))
