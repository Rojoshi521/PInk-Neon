extends Node2D
## One lightweight scene per seven-tile block. All animation is clocked
## by the director. Static damage redraws only when the scene changes.
const CB = preload("res://scripts/map/cell_builder.gd")
const Builder = preload("res://scripts/map/piece_builder.gd")
const Art = preload("res://scripts/map/street_life_art.gd")
const Motion = preload("res://scripts/map/street_motion.gd")
const WIDTH := CB.TILE_W*Builder.SIZE
const LIMIT := 32
var grid: Vector2i
var lift := 0.
var clock := 0.
var phase := 0.
var variation := 0
var glass_broken := false
var sign_broken := false
var watching := false
var look := 0.
var dark := false
var exposed := true
var portals := [true,true]
var marks := []
var tags := []
var tag_spots := []
var drains := []
var lamps := []
var fans := []
var machines := []
var drops := []
var lane := []
var back := Node2D.new()
var stains := Node2D.new()
var ground := Node2D.new()
var sky := Node2D.new()
var shop := Node2D.new()
var signboard := Node2D.new()
var signal_lamp := Node2D.new()
var dressing := true
var has_shop := true
var has_sign := true
var faces := []
var decks := []


func layer(node: Node2D, z: int, paint: Callable):
	node.z_index = z
	add_child(node)
	node.draw.connect(paint)


func fixture(prop: Node2D, paint: Callable):
	add_child(prop)
	var face := Node2D.new()
	prop.add_child(face)
	face.position.y = -lift
	face.draw.connect(paint.bind(face))
	faces.append(face)


func setup(block: Node2D, terrain, key: int, number: int):
	y_sort_enabled = true
	var piece: Dictionary = block.get_meta("piece")
	grid = block.get_meta("grid")
	lift = piece.base_level*CB.Elevation.STEP
	var cell := Builder.resolve_cell(piece,piece.cells[0].id)
	var rng := RandomNumberGenerator.new()
	rng.seed = key
	phase = rng.randf_range(0.,16.)
	variation = posmod(key,3)
	dressing = not cell.get("handmade",false)
	has_shop = dressing and (number==0 or variation!=2 or piece.get("kind")=="Sanctuary")
	has_sign = dressing and (number==0 or variation!=1)
	for root in block.get_children():
		if root.has_meta("cell_id"):
			scan(root)
	var clear := []
	for x in Builder.SIZE:
		for y in Builder.SIZE:
			var local := Vector2i(x,y)
			var pos := CB.tile_pos(x,y)
			var tile: Dictionary = terrain.tiles.get(grid*Builder.SIZE+local,{})
			if tile.get("kind")=="hole" and not drains.has(pos):
				drains.append(pos)
			if tile.is_empty() and terrain.generator.clear_tile(local,cell):
				clear.append(local)
	Builder._shuffle(clear,rng)
	for local in clear:
		var p := CB.tile_pos(local.x,local.y)
		if p.distance_to(CB.tile_pos(3,3))<780:
			tag_spots.append(p)
		if lane.is_empty():
			for axis in [Vector2i.RIGHT,Vector2i.DOWN]:
				if local+axis in clear:
					lane = [p,CB.tile_pos(local.x+axis.x,local.y+axis.y)]
					break
	if not tag_spots:
		tag_spots.append(CB.tile_pos(1,3))
	for i in 74:
		var p := CB.tile_pos(rng.randf_range(-.4,6.4),rng.randf_range(-.4,6.4))
		drops.append(Vector3(p.x,p.y,rng.randf()))
	# The train passes behind the skyline, clear of the playable facade.
	layer(back,-12,_back)
	layer(stains,-7,_stains)
	layer(ground,-6,_street)
	layer(sky,3,_sky)
	for canvas in [back,stains,ground,sky]:
		canvas.position.y = -lift
	back.position.y -= 285.
	# Keep the center of each edge free for the four traversal lanes.
	shop.position = CB.tile_pos(1.52,.03)
	signboard.position = CB.tile_pos(.02,4.62)
	signal_lamp.position = CB.tile_pos(4.1,6.23)
	if has_shop:
		fixture(shop,_shop)
	else:
		shop.free()
	if has_sign:
		fixture(signboard,_sign)
	else:
		signboard.free()
	if dressing and (number==0 or piece.theme=="street" or number%3==1):
		fixture(signal_lamp,_signal)
	else:
		signal_lamp.free()


func scan(root: Node2D):
	for obj in root.get_children():
		if obj.is_in_group("light_fixture") and obj.has_method("is_lit"):
			lamps.append(obj)
		if obj.is_in_group("walkable") and not obj.district:
			decks.append(obj)
		if obj.get_meta("street_kit","") in ["kit:cooler","kit:vent"]:
			fans.append(obj.get_node("Sprite"))
		if obj.get_meta("station","")=="microchips" or String(obj.name).begins_with("Vending"):
			var strip := Node2D.new()
			strip.position.y = -lift-64
			obj.add_child(strip)
			strip.draw.connect(_machine.bind(strip))
			machines.append(strip)
	for tile in root.get_node("Floor").get_children():
		if tile.has_meta("manhole"):
			drains.append(tile.position)


func animate(time: float, player, combat: bool):
	clock = time
	var relative: Vector2 = to_local(player.global_position)
	watching = combat and absf(relative.x)+2.*absf(relative.y-3.*CB.TILE_H*2.)<=WIDTH
	dark = lamps.size()>0 and lamps.all(func(l): return not is_instance_valid(l) or l.is_broken())
	if dressing:
		if has_shop:
			look = clampf((relative.x-shop.position.x)*.005,-1,1)
		var director = get_tree().get_first_node_in_group("run_director")
		var wall = director.routes.active_wall() if director else null
		for prop in [shop,signboard,signal_lamp]:
			if not is_instance_valid(prop):
				continue
			var d: Vector2 = relative-prop.position-Vector2.DOWN*(player.height-lift)
			var faded := absf(d.x)<178 and d.y>-290 and d.y<122
			if is_instance_valid(wall):
				var box := Rect2(prop.global_position-Vector2(145,245+lift),Vector2(290,306))
				faded = faded or wall.blocked_by(box)
			prop.modulate.a = .23 if faded else 1.
		for face in faces:
			face.queue_redraw()
	for i in lamps.size():
		var lamp = lamps[i]
		if is_instance_valid(lamp):
			var f := fposmod(clock+phase+i*4.5,10.6)
			# Only dim the art. Lamp state, durations and exposure stay intact.
			if lamp.is_lit() and (f<.07 or (f>.13 and f<.22)):
				lamp.modulate.r = .48
				lamp.modulate.g = .48
				lamp.modulate.b = .58
			else:
				lamp.modulate.r = 1.
				lamp.modulate.g = 1.
				lamp.modulate.b = 1.
	for fan in fans:
		fan.rotor_angle = clock*2.6+phase
		fan.queue_redraw()
	for machine in machines:
		if is_instance_valid(machine):
			machine.queue_redraw()
	back.queue_redraw()
	ground.queue_redraw()
	sky.queue_redraw()


func shot(a: Vector2, b: Vector2, height: float):
	if not dressing or height<lift+34 or height>lift+174:
		return
	for prop in [signboard,shop]:
		if not is_instance_valid(prop):
			continue
		if (prop==signboard and sign_broken) or (prop==shop and glass_broken):
			continue
		var at: Vector2 = prop.global_position
		var left := at+Vector2(-116,58) if prop==signboard else at+Vector2(-99,-49)
		var right := at+Vector2(116,-58) if prop==signboard else at+Vector2(27,13)
		if Geometry2D.segment_intersects_segment(a,b,left,right)!=null:
			shatter(prop)


func damage_near(point: Vector2, radius: float):
	if not dressing:
		return
	for prop in [signboard,shop]:
		if is_instance_valid(prop) and ((prop.global_position-point)*Vector2(1,2)).length()<=radius+88:
			shatter(prop)


func shatter(prop: Node2D):
	if prop==shop:
		if glass_broken:
			return
		glass_broken = true
	else:
		if sign_broken:
			return
		sign_broken = true
	prop.get_child(0).queue_redraw()
	stains.queue_redraw()


func surface_height(point: Vector2) -> float:
	var height := lift
	for deck in decks:
		height = maxf(height,deck.height_at(point))
	return height


func scorch(point: Vector2, radius: float, height: float, rubble := false):
	var p := to_local(point)
	for mark in marks:
		if mark.point.distance_squared_to(p)<1600 and absf(height-mark.height)<12:
			mark.radius = maxf(mark.radius,radius)
			mark.rubble = mark.rubble or rubble
			mark.canvas.queue_redraw()
			return
	if marks.size()>=LIMIT:
		return
	var stamp := {"point":p,"radius":radius,"height":height,"rubble":rubble,"canvas":stains}
	marks.append(stamp)
	# The deck sorts in front of the pavement, so bind its decals to it.
	if height>lift+2.:
		for deck in decks:
			if absf(deck.height_at(point)-height)<3.:
				var spot := Node2D.new()
				deck.add_child(spot)
				spot.global_position = point-Vector2.DOWN*height
				stamp.canvas = spot
				spot.draw.connect(_paint_deck.bind(stamp))
				return
	stains.queue_redraw()


func _paint_deck(stamp: Dictionary):
	Motion.scorch(stamp.canvas,Vector2.ZERO,minf(82.,stamp.radius),stamp.rubble)


func tag(title: String):
	if not tags.has(title):
		tags.append(title)
		stains.queue_redraw()


func _stains():
	for mark in marks:
		if mark.canvas==stains:
			Motion.scorch(stains,mark.point+Vector2.UP*(mark.height-lift),mark.radius,mark.rubble)
	if glass_broken or sign_broken:
		for fixture in [shop,signboard]:
			if not is_instance_valid(fixture):
				continue
			if (fixture==shop and not glass_broken) or (fixture==signboard and not sign_broken):
				continue
			for i in 22:
				var p: Vector2 = fixture.position+Vector2(sin(i*4.2)*87,37+cos(i*7.6)*28)
				var v := Vector2.from_angle(i)*Vector2(13,7)
				stains.draw_colored_polygon([p-v,p+v,p+v.orthogonal()*.4],Color("97ecffbd") if fixture==shop else Art.EDGE)
	for i in tags.size():
		Motion.graffiti(stains,tag_spots[i%tag_spots.size()],tags[i],i)


func _back():
	if exposed:
		Motion.rail(back,clock,grid,WIDTH,portals)


func _street():
	var t := clock+phase
	for drop in drops:
		var life := fposmod(t*.92+drop.z,1.)
		var p := Vector2(drop.x,drop.y)
		if life<.23:
			ground.draw_set_transform(p,0,Vector2(1,.5))
			ground.draw_circle(Vector2.ZERO,2+life*99,Color(.66,.77,1.,.42*(1.-life/.23)),false,1.7,true)
			ground.draw_set_transform(Vector2.ZERO)
			for side in [-1,1]:
				var sp := p+Vector2(side*life*67,-sin(life*13)*9)
				ground.draw_line(sp,sp+Vector2.DOWN*3,Color("b5eeff77"),1.7,true)
	for i in 3:
		var f := fposmod(t*.084+i*.38,1.)
		var flutter := sin(t*5+i)
		var p := CB.tile_pos(f*7-.5,i*2+1+sin(t*1.8+i)*.24)
		ground.draw_set_transform(p-Vector2(0,absf(flutter)*18),flutter*.75,Vector2(1,.68))
		ground.draw_rect(Rect2(-14,-6,28,13),Color("c5bcc9ae"))
		ground.draw_rect(Rect2(-9,-4,7,9),Color("ab557a"))
		ground.draw_line(Vector2(1,-2),Vector2(11,-2),Art.INK,2)
	ground.draw_set_transform(Vector2.ZERO)
	if lane:
		var run := fposmod(t,12.)
		if run<5:
			var k := smoothstep(0.,1.5,run)-smoothstep(3.,4.85,run)
			Motion.rat(ground,lane[0].lerp(lane[1],k),run,signi(lane[1].x-lane[0].x)*(1 if run<3 else -1))


func _sky():
	for pos in drains:
		Motion.mist(sky,pos,clock+phase)
	var t := clock+phase
	var flight := fposmod(t,18.)
	if flight<7:
		var k := flight/7.
		var p := Vector2(2300*k-1150,175+300*k+sin(t*4)*14)
		Motion.courier(sky,p,t,.91)
	if has_shop:
		var beat := fposmod(t+7.,15.)
		if beat<9.:
			var fly := smoothstep(4.5,5.1,beat)
			var perch := shop.position+Vector2(104,-152)
			var pos := perch+Vector2(-230*maxf(0.,beat-4.5),-fly*125+sin(t*5)*fly*13)
			Motion.pigeon(sky,pos,t,fly)
	for drop in drops:
		var life := fposmod(t*.92+drop.z,1.)
		if life>.43:
			var p := Vector2(drop.x,drop.y)+Vector2(88,-730)*(1.-life)
			sky.draw_line(p,p+Vector2(3,-25),Color("92ceff43"),1.6,true)


func _shop(c: Node2D):
	Art.kiosk(c,clock+phase,[Art.PINK,Art.ICE,Art.GOLD][variation],watching,look,glass_broken,dark)


func _sign(c: Node2D):
	Art.ad(c,clock+phase,variation,sign_broken,dark)


func _signal(c: Node2D):
	Art.signal_post(c,clock+phase,dark)


func _machine(c: Node2D):
	if dark:
		return
	for i in 5:
		c.draw_rect(Rect2(-27+i*11,-3,8,6),Art.ICE if i==int((clock+phase)*4)%5 else Art.PINK.darkened(.4))
