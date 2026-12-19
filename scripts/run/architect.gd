extends "res://scripts/npc_wander.gd"
## All positions in a plan are tile coordinates. The painted outline is also the damage test.
const CB = preload("res://scripts/map/cell_builder.gd")
const ORDER := ["columns","zoning","fold","erase"]
const LATE := ["fold","columns","erase","zoning"]
const LENGTH := {"arrival":1.7,"idle":1.15/Pace.MOVEMENT,"columns":3.35,"zoning":3.55,"fold":2.65,"erase":2.85,"rebuild":4.,"stunned":2.8,"defeat":.6}
const CUES := {"arrival":"ASSEMBLING","columns":"PILE DRIVER   /   KEEP MOVING","zoning":"REZONE   /   CHANGE TILES","fold":"FOLD   /   LEAVE THE SEAMS","erase":"ERASURE   /   REACH THE SAFE BLOCK","rebuild":"REBUILD   /   BREAK THE CORE","stunned":"CORE BROKEN   /   DOUBLE DAMAGE","idle":"","defeat":"CITY OFFLINE"}
const BREAK_DAMAGE := 180.
var boss_id := "architect"
var arena: Node2D
var plan := Node2D.new()
var action := "arrival"
var elapsed := 0.
var phase_two := false
var sequence := 0
var marks := []
var volley := 0
var target_tile := Vector2.ZERO
var origin_tile := Vector2.ZERO
var repair_hp := 0.
var safe_tile := Vector2.ZERO
var speaker := AudioStreamPlayer2D.new()
static var sounds := {}

func _ready():
	display_name = "THE ARCHITECT"
	max_health = 2250.*Run.enemy_health_mult()
	nameplate_height = 352
	is_elite = true
	use_artist_colors = true
	respawn_time = 0
	drop_chance = 0
	super._ready()
	player = get_tree().get_first_node_in_group("player")
	player.get_node("Camera2D").frame_boss(self)
	if arena.has_node("Stage"):
		arena.get_node("Stage").boss = self
	_set_state(State.CHASE)
	nameplate.hide()
	plan.name = "Blueprint"
	plan.z_index = -3
	arena.add_child(plan)
	plan.draw.connect(_paint)
	speaker.bus = EnemyAudio.BUS
	speaker.max_distance = 3600
	add_child(speaker)
	_cast("arrival")

func _buff_drop_chance() -> float:
	return 0.

func light_hit(_colour: String, _light: Node) -> Variant:
	return null

func _cue(key: String):
	if Settings.enemy_volume<=0 or EnemyAudio.silent_simulation: return
	if not sounds.has(key):
		var clip := AudioStreamWAV.new()
		clip.mix_rate = 22050
		clip.format = AudioStreamWAV.FORMAT_16_BITS
		var hz: float = {"arrival":80,"columns":136,"zoning":215,"fold":310,"erase":95,"rebuild":170,"stunned":730,"defeat":430,"crush":60}[key]
		var samples := PackedByteArray()
		var duration := .36 if key=="crush" else 1.1
		samples.resize(2*roundi(duration*clip.mix_rate))
		for i in range(samples.size()/2):
			var t := float(i)/clip.mix_rate
			var a := TAU*hz*t
			var env := minf(1.,t*130.)*pow(1.-t/duration,2.)
			var v := .45*sin(a+sin(a*1.502)*2)+.28*sin(a*(.5+.18*t))
			if key=="crush": v = .68*sin(a+16.*(1.-exp(-62*t)))+.27*sin(1740*t+sin(a*5.)*14)*exp(-25*t)
			elif key in ["stunned","defeat"]: v = .5*sin(a*(1.-.45*t))+.24*sin(a*2.012)
			elif key=="rebuild": v = .42*sin(a*(1.+t))+.37*sin(a*(1.+t)*1.5)
			samples.encode_s16(i*2,roundi(v*env*24500))
		clip.data = samples
		sounds[key] = clip
	speaker.stream = sounds[key]
	speaker.volume_db = linear_to_db(Settings.enemy_volume*.01)-2.
	speaker.play()

func status() -> String:
	var label: String = CUES[action]
	if action=="rebuild":
		label += "   %d / %d" % [maxi(0,int(repair_hp-health)),int(BREAK_DAMAGE)]
	return label

func _tile(point: Vector2) -> Vector2:
	return CB.tile_of(arena.to_local(point))

func _project(point: Vector2) -> Vector2:
	return CB.tile_pos(point.x,point.y)

func _zone(center: Vector2, radius: Vector2, delay: float, damage: float, kind: String):
	var lo := (center-radius).max(Vector2(-.5,-.5))
	var hi := (center+radius).min(Vector2(8.5,8.5))
	if hi.x<=lo.x or hi.y<=lo.y: return
	var polygon := PackedVector2Array([_project(lo),_project(Vector2(hi.x,lo.y)),_project(hi),_project(Vector2(lo.x,hi.y))])
	marks.append({"shape":polygon,"at":elapsed+delay,"start":elapsed,"damage":damage,"kind":kind,"fired":false})

func _cast(move: String):
	action = move
	elapsed = 0.
	volley = 0
	marks.clear()
	if move!="idle": _cue(move)
	var hero := _tile(player.global_position)
	match move:
		"idle":
			origin_tile = _tile(global_position)
			var dir := (hero-Vector2(4,4)).normalized()
			target_tile = Vector2(4,4)+dir*1.55+dir.orthogonal()*(1.45 if sequence%2==0 else -1.45)
		"rebuild":
			repair_hp = health
			phase_two = true
			sequence = 0
		"zoning":
			# Adjacent 3x3 blocks alternate. The second set only appears after the first lands.
			_checker(0)
		"fold":
			for i in range(-1,2):
				_zone(Vector2(hero.x+i*3,4),Vector2(.52,5),1.25,26,"seam")
		"erase":
			safe_tile = hero.round().clamp(Vector2(1,1),Vector2(7,7))
			safe_tile += Vector2(1.5 if hero.x<4 else -1.5,1.5 if hero.y<4 else -1.5)
			var r := 1. if phase_two else 1.25
			# Four rectangles leave a real hole around the beacon.
			for s in [-1,1]:
				_zone(Vector2(safe_tile.x+s*(r+5),4),Vector2(5,5),2.25,42,"erase")
				_zone(safe_tile+Vector2(0,s*(r+5)),Vector2(r,5),2.25,42,"erase")
	plan.queue_redraw()

func _checker(parity: int):
	for i in 3:
		for j in 3:
			if (i+j+sequence)%2==parity:
				_zone(Vector2(1+i*3,1+j*3),Vector2(1.5,1.5),1.35,29,"tile")

func _chase(delta: float):
	if not is_instance_valid(player) or player.dead or not is_instance_valid(arena): return
	velocity = Vector2.ZERO
	elapsed += delta
	if action=="rebuild" and repair_hp-health>=BREAK_DAMAGE:
		_cast("stunned")
	if action=="idle":
		if root_timer<=0:
			global_position = arena.to_global(_project(origin_tile.lerp(target_tile,smoothstep(0.,1.,elapsed/LENGTH.idle))))
	elif action=="columns" and volley<(4 if phase_two else 3) and elapsed>=volley*.63:
		_zone(_tile(player.global_position),Vector2.ONE*.97,.82,23,"pillar")
		volley += 1
	elif action=="zoning" and volley==0 and elapsed>=1.55:
		_checker(1)
		volley += 1
	elif action=="fold" and volley==0 and elapsed>=1.3:
		var hero := _tile(player.global_position)
		for i in range(-1,2):
			_zone(Vector2(4,hero.y+i*3),Vector2(5,.52),.98,26,"seam")
		volley += 1
	_resolve()
	if elapsed>=LENGTH[action]:
		if action=="rebuild":
			health = minf(max_health,health+max_health*.12)
			nameplate.health = health
			FloatText.show_at(get_parent(),global_position-Vector2(0,315),"REBUILT   +12%",Color.WHITE,25)
		if not phase_two and health<=max_health*.5:
			_cast("rebuild")
		elif action=="idle" or action=="arrival":
			_cast(get_meta("rehearse",(LATE if phase_two else ORDER)[sequence%4]))
			sequence += 1
		else:
			_cast("idle")
	plan.queue_redraw()

func _resolve():
	var strike := 0.
	var impact := false
	for mark in marks:
		if mark.fired or elapsed<mark.at: continue
		mark.fired = true
		impact = true
		if Geometry2D.is_point_in_polygon(arena.to_local(player.global_position),mark.shape):
			strike = maxf(strike,mark.damage)
	if impact:
		sprite.burst = 1.
		_cue("crush")
	if strike>0 and player.is_in_group("player") and player.dash_timer<=0 and player._vault_lift<65:
		player.hit(strike*Run.enemy_damage_mult(),player.global_position-Vector2(0,85),global_position.direction_to(player.global_position),{"kind":"hazard","attacker":self})

func hit(damage: float, point: Vector2, direction: Vector2, info := {}):
	if action=="stunned": damage *= 2.
	super.hit(damage,point,direction,info)

func _go_down():
	if dead: return
	_cast("defeat")
	super._go_down()

func _update_animation(delta: float):
	_update_hit_feedback(delta)
	if dead: elapsed += delta
	var direction := 0.
	if is_instance_valid(player): direction = (player.global_position.x-global_position.x)/320.
	sprite.pose(action,elapsed/LENGTH[action],phase_two,direction,delta)

func _paint():
	for mark in marks:
		var age: float = elapsed-mark.at
		if age>.34: continue
		var p: PackedVector2Array = mark.shape
		var edge := p.duplicate()
		edge.append(p[0])
		var fill := clampf((elapsed-mark.start)/(mark.at-mark.start),0.,1.)
		plan.draw_colored_polygon(p,Color(.01,.01,.02,.76))
		plan.draw_polyline(edge,Color.BLACK,12)
		plan.draw_polyline(edge,Color.WHITE,3+fill*3)
		var c := (p[0]+p[2])*.5
		if not mark.fired:
			var ring := PackedVector2Array()
			for v in edge: ring.append(c.lerp(v,maxf(.01,1.-fill)))
			plan.draw_polyline(ring,Color(1,1,1,.8),3)
			for i in range(1,9):
				plan.draw_line(p[0].lerp(p[1],i*.1),p[3].lerp(p[2],i*.1),Color(1,1,1,.18+fill*.22),4)
		else:
			var a := 1.-age/.34
			var up := Vector2.UP*sin(age/.34*PI)*(168. if mark.kind=="pillar" else 50.)
			plan.draw_colored_polygon(p,Color(1,1,1,a))
			for i in 4:
				plan.draw_line(p[i],p[i]+up,Color(1,1,1,a),6)
			plan.draw_polyline(Transform2D(0.,up)*edge,Color(1,1,1,a),5)
	if action=="erase" and elapsed<2.25:
		var at := _project(safe_tile)
		plan.draw_string_outline(ThemeDB.fallback_font,at+Vector2(-43,10),"SAFE",0,-1,31,9,Color.BLACK)
		plan.draw_string(ThemeDB.fallback_font,at+Vector2(-43,10),"SAFE",0,-1,31,Color.WHITE)

