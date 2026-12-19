extends Node2D
## One tile mask drives both the painted tell and hit test. Timed on enemy seconds.
const Board = preload("res://scripts/map/arcade_floor.gd")
# Warning, base damage, damage kind, recovery, cue
const MOVES := {
	"drop":[.75,14,"explosive",.4,"rgb01_mortar"],
	"grab":[.65,12,"melee",.55,"rampage_punch"],
	"snap":[.5,13,"melee",.45,"rampage_slam"],
	"rush":[.8,16,"melee",.5,"rampage_overdrive"],
	"spill":[.6,9,"explosive",.35,"rgb01_nest"],
	"jackpot":[1.,15,"explosive",1.2,"prism_bass"],
	"scan":[.8,12,"beam",.35,"prism_lasers"],
	"whip":[.55,16,"melee",.45,"rgb01_sweep"],
	"channel":[1.4,0,"light",.45,"prism_spotlight"],
	"dead_air":[.9,14,"beam",.45,"prism_mirror"],
	"pattern":[.85,13,"beam",.4,"prism_pulse"],
	"signal":[1.4,11,"beam",1.,"prism_blackout"]
}
const HUES := ["orange","blue","purple"]
const COLOURS := [Color("ff972f"),Color("388aff"),Color("ae58ff")]
var boss
var board
var pit := false
var active := ""
var tiles := []
var copies := []
var origin := Vector2i.ZERO
var target := Vector2i.ZERO
var direction := Vector2i.ZERO
var relay := Vector2i(-1,-1)
var hold := 0.
var wave := 0
var count := 1
var next := 0.
var start := 0.
var previous_ult := false
var channel := -1
var scan := 0
var pressure := 0.
var rush_start := Vector2.ZERO
var rush_end := Vector2.ZERO
var rush_hit := false
var flashes := []
var flash_time := 0.

func bind_boss(foe, paint) -> void:
	boss = foe
	pit = boss.boss_id=="pinch"
	board = paint
	position = board.position
	z_index = -6
	boss.tree_exiting.connect(_clear)

func _process(_delta: float) -> void:
	if not is_instance_valid(boss) or boss.dead:
		_clear()

func _clear() -> void:
	hide()
	set_process(false)
	_clear_copies()

func _clear_copies() -> void:
	for c in copies:
		if is_instance_valid(c): c.queue_free()
	copies.clear()

func _tile(node: Node2D) -> Vector2i:
	return Board.tile(to_local(node.global_position)).clamp(Vector2i.ZERO,Vector2i(8,8))

func tick(dt: float) -> void:
	for t in board.disabled.keys():
		board.disabled[t] -= dt
		if board.disabled[t]<=0:
			board.disabled.erase(t)
			board.queue_redraw()
	if flash_time>0:
		flash_time -= dt
		queue_redraw()
	var rig = boss.rig
	rig.damaged = boss.health <= boss.max_health*(.5 if pit else .45)
	if active!="":
		_advance(dt)
		return
	if rig.action in ["jam","mute"]: return
	boss.cooldown -= dt
	# Let the strike pose release smoothly during the first part of recovery.
	if rig.action in MOVES: return
	var offset: Vector2 = (boss.player.global_position-boss.global_position)/boss.ISO
	var order: Array = boss.ROTATIONS[boss.boss_id]
	var move: String = order[boss.sequence%order.size()]
	var special: bool = boss._ultimate_ready() and not previous_ult
	if special: move = "jackpot" if pit else "signal"
	if boss.has_meta("rehearse"):
		move = boss.get_meta("rehearse")
		special = false
	var close := move in ["snap","whip","grab","spill"]
	var reach := 830. if move=="grab" else 415.
	if offset.length() > (reach if close else 335.):
		boss._move_to(boss.player.global_position,boss.chase_speed,dt,boss.player.on_piece)
		rig.action = "walk"
	else:
		rig.action = "idle"
	boss._face(offset)
	rig.facing = boss.facing
	if boss.cooldown>0: return
	if close and offset.length()>reach:
		pressure += dt
		if pressure<1. or boss.has_meta("rehearse"): return
		move = "drop" if pit else "scan"
	pressure = 0.
	previous_ult = special
	if special: boss.ultimates_used += 1
	else: boss.sequence += 1
	begin(move)

func begin(move: String) -> void:
	_clear_copies()
	active = move
	wave = 0
	start = 0.
	next = MOVES[move][0]
	count = 3 if move in ["signal","scan","jackpot"] else 1
	if move=="snap" and boss.rig.damaged: count = 2
	origin = _tile(boss)
	target = _tile(boss.player)
	var diff := target-origin
	direction = Vector2i(signi(diff.x),0) if absi(diff.x)>absi(diff.y) else Vector2i(0,signi(diff.y))
	if direction==Vector2i.ZERO: direction = Vector2i.DOWN
	relay = Vector2i(-1,-1)
	hold = 0.
	rush_hit = false
	boss.struck.clear()
	boss.rig.play_action(move,boss.facing)
	boss.rig.cue = next
	EnemyAudio.play(boss,MOVES[move][4],EnemyAudio.Lane.BOSS)
	match move:
		"channel":
			channel = (channel+1)%3
			relay = Vector2i(2 if target.x>4 else 6,2 if target.y<=4 else 6)
		"signal":
			relay = Board.RELAYS[0]
		"scan":
			scan = -1 if target.y>5 or (boss.rig.damaged and scan==1 and target.y>=2) else 1
		"dead_air":
			for i in (2 if boss.rig.damaged else 1):
				var clone = boss.Arenas.RIGS.madame_static.instantiate()
				clone.duplicate_screen = true
				clone.position = position+Board.pos(Vector2i(1+6*i,7-i*6))
				clone.modulate = Color(1,1,1,.76)
				get_parent().add_child(clone)
				copies.append(clone)
		"rush":
			var horiz := absi(target.y-4)<=absi(target.x-4)
			var a := Vector2i(1,4) if horiz else Vector2i(4,1)
			var b := Vector2i(8,8)-a
			if origin.distance_squared_to(a)>origin.distance_squared_to(b):
				var tmp := a
				a = b
				b = tmp
			rush_start = Board.pos(a)
			rush_end = Board.pos(b)
			direction = (b-a).sign()
			origin = a
		"grab":
			# Extend the lane through the target so a sidestep can bait a chute.
			var endpoint := (origin+direction*4).clamp(Vector2i.ZERO,Vector2i(8,8))
			boss.rig.reach = to_global(Board.pos(endpoint))-boss.global_position
	_build_mask()

func _build_mask() -> void:
	tiles.clear()
	for x in 9:
		for y in 9:
			var t := Vector2i(x,y)
			var v := t-origin
			var along := v.x*direction.x+v.y*direction.y
			var side := absi(v.x*direction.y-v.y*direction.x)
			var mark := false
			match active:
				"drop":
					var slope := -1 if (target.x-4)*(target.y-4)<0 else 1
					var shift := 1 if target.x==0 or (target.y==0 and slope==1) or (target.y==8 and slope==-1) else 0
					if target.x==8 or (target.y==8 and slope==1) or (target.y==0 and slope==-1): shift = -1
					mark = y-target.y==slope*(x-target.x) and absi(x-target.x-shift)<=1
				"grab": mark = side==0 and along in range(0,5)
				"snap": mark = side<=1 and along*(1 if wave==0 else -1) in range(0,3)
				"rush": mark = side==0 and along in range(0,7)
				"spill": mark = v!=Vector2i.ZERO and v.x in [-2,0,2] and v.y in [-2,0,2]
				"jackpot":
					var ring := maxi(absi(x-4),absi(y-4))
					mark = [ring==4,x==4 or y==4,ring<=1][2-wave if boss.ultimates_used==2 else wave]
				"scan": mark = y==target.y+scan*wave
				"whip": mark = along in range(0,4) and side==along
				"channel": mark = x>4 if target.x>4 else x<4
				"dead_air":
					var path := Vector2(target-origin).normalized()
					if path==Vector2.ZERO: path = Vector2.DOWN
					mark = absf(Vector2(v).cross(path))<.56 and Vector2(v).dot(path)>=0
				"pattern": mark = (x/2+y/2)%2==(target.x/2+target.y/2)%2
				"signal":
					var safe: Vector2i = Board.RELAYS[posmod(wave*(-1 if boss.ultimates_used==2 else 1),4)]
					mark = x!=4 and y!=4 and ((x-4)*(safe.x-4)<0 or (y-4)*(safe.y-4)<0)
			if mark: tiles.append(t)
	queue_redraw()

func _advance(dt: float) -> void:
	var now: float = boss.rig.elapsed
	queue_redraw()
	if relay.x>=0:
		var hero = get_tree().get_first_node_in_group("player")
		if hero and _tile(hero)==relay:
			hold += dt
			if hold>=.35:
				if active=="signal" and wave==0:
					count = 1
					relay = Vector2i(-1,-1)
				else:
					_finish("mute",1.25)
					return
		else: hold = 0.
	if active=="rush":
		if now<next:
			boss.global_position = boss.global_position.lerp(to_global(rush_start),minf(1.,dt/maxf(dt,next-now)))
			return
		var f := clampf((now-next)/.6,0.,1.)
		boss.global_position = to_global(rush_start.lerp(rush_end,f))
		if not rush_hit and _tile(boss.player) in tiles and _tile(boss)==_tile(boss.player):
			boss._strike(0,16,"melee",330.)
			rush_hit = true
		if f>=1.: _finish()
		return
	if now<next: return
	flash_time = .17
	flashes = tiles.duplicate()
	var victim := _tile(boss.player)
	if not pit and active in ["scan","whip","signal"]:
		var street := get_tree().get_first_node_in_group("street_terrain")
		if street and street.reactions.short_circuit(tiles): return
	var contact: bool = victim in tiles and not boss._protected_target() and absf(boss.height-boss.player.height)<48
	var data: Array = MOVES[active]
	EnemyAudio.play(boss,"rampage_hit" if pit else "prism_ray",EnemyAudio.Lane.BOSS)
	if contact:
		if active=="channel":
			boss.player.light_hit(HUES[channel],null,.5,boss.display_name)
		elif active=="grab":
			var pull: Vector2 = (boss.global_position-boss.player.global_position).normalized()
			boss.player.hit(12*Run.enemy_damage_mult(),boss.player.global_position,pull,
				{"kind":"melee","attacker":boss,"knockback":690.})
		else: boss._strike(0 if active=="scan" else wave,data[1],data[2])
	elif active=="grab":
		for t in Board.CHUTES:
			if t!=origin and t in tiles and not board.disabled.has(t):
				board.disabled[t] = 6.
				board.queue_redraw()
				_finish("jam",1.6)
				return
	wave += 1
	if wave>=count:
		if active=="jackpot": _finish("jam",1.2)
		elif active=="signal" and count==1: _finish("mute",1.25)
		else: _finish()
		return
	start = next
	next += {"jackpot":.95,"signal":1.25,"snap":.55,"scan":.4}[active]
	boss.rig.cue = next
	_build_mask()

func _finish(state := "idle", duration := 0.) -> void:
	boss.cooldown = MOVES[active][3] if duration==0 else 0.
	active = ""
	tiles.clear()
	_clear_copies()
	relay = Vector2i(-1,-1)
	if state=="idle":
		boss.rig.duration = boss.rig.elapsed + .27
	else:
		boss.rig.play_action(state,boss.facing)
		boss.rig.duration = duration
	queue_redraw()

func _draw() -> void:
	if not is_instance_valid(boss) or boss.dead: return
	if flash_time>0:
		for t in flashes:
			draw_colored_polygon(Board.diamond(Board.pos(t),.96),Color(Color.WHITE,flash_time*4))
	if active=="": return
	var progress := clampf((boss.rig.elapsed-start)/(next-start),0.,1.)
	var col: Color = COLOURS[channel] if active=="channel" else Board.RED
	for t in tiles:
		var p := Board.pos(t)
		draw_colored_polygon(Board.diamond(p,.98),Color(col,.18+.38*progress))
		draw_polyline(Board.diamond(p,.95),col,4,true)
		draw_polyline(Board.diamond(p,.9*progress+.04),Color(Color.WHITE,.75),2,true)
		if active in ["drop","spill","jackpot"]:
			var h := p-Vector2(0,(1.-progress)*165)
			var hue: Color = [Board.RED,Board.GOLD,Board.CYAN][2-wave if active=="jackpot" and boss.ultimates_used==2 else wave]
			draw_circle(h,27,Board.DARK)
			draw_circle(h,22,hue if active!="spill" else Board.GOLD)
			draw_line(h-Vector2(20,0),h+Vector2(20,0),Board.DARK,6)
			draw_circle(h-Vector2(6,10),6,Color.WHITE)
		if active=="rush":
			var d := Board.pos(direction+Vector2i(4,4)).normalized()*33
			draw_polyline([p-d+d.orthogonal(),p+d,p-d-d.orthogonal()],Color.WHITE,7,true)
	if active=="dead_air":
		for copy in copies:
			draw_dashed_line(to_local(copy.global_position),Board.pos(target),Board.PURPLE,7,19,true)
	if relay.x>=0:
		var p := Board.pos(relay)
		draw_polyline(Board.diamond(p,.95),Color.WHITE,9,true)
		draw_arc(p,42,0,TAU*maxf(.01,hold/.35),40,Board.CYAN,9,true)
		draw_string(ThemeDB.fallback_font,p-Vector2(94,50),"HOLD TO MUTE",HORIZONTAL_ALIGNMENT_CENTER,188,21,Color.WHITE)
