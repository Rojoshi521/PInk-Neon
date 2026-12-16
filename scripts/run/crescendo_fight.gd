extends "res://scripts/run/encore_fight.gd"
const NOTES := ["hammer","gliss","cross","echo","rest","duet"]
var previous := NONE
var pending := -1
var history := []
var chord := []
var chain := []
var jam := false
var last_note := -1
var ghost := false
var pressed := false
var silence := 0.

func _init():
	special = "chord"

func _passive(dt: float) -> void:
	silence += dt
	for t in board.disabled.keys():
		board.disabled[t] -= dt
		if board.disabled[t]<=0:
			board.disabled.erase(t)
			board.queue_redraw()
	var here := tile(hero)
	if here==previous: return
	previous = here
	var key := FloorArt.KEYS.find(here)
	if key<0 or board.disabled.has(here) or active=="chord": return
	EnemyAudio.play(boss,"prism_kick",EnemyAudio.Lane.BOSS,.04,.75+.11*key)
	if pending>=0 or jam: return
	pending = key
	board.disabled[here] = 4.
	board.lit = key
	board.queue_redraw()
	if key in chain: chain.clear()
	chain.append(key)
	history.append(key)
	if history.size()>3: history.pop_front()
	if chain.size()==3:
		jam = true
		chain.clear()

func _next_move() -> String:
	if pending>=0:
		pressed = true
		var move: String = NOTES[pending]
		pending = -1
		return move
	pressed = false
	if boss.sequence%2==1 and silence<3. and not boss._ultimate_ready(): return ""
	return super._next_move()

func _start() -> void:
	var id := NOTES.find(active)
	if id>=0:
		silence = 0.
		ghost = low and last_note==id and active!="echo"
		last_note = id
		light_note(id)
		match active:
			"hammer","echo": marked.append(target)
			"gliss": mask(func(_x,y): return y==target.y)
			"cross": mask(func(x,y): return x==target.x or y==target.y)
			"rest": mask(func(x,y): return maxi(absi(x-target.x),absi(y-target.y))==1)
			"duet": mask(func(x,_y): return x==target.x or x==8-target.x)
	elif active=="sweep":
		mask(func(_x,y): return y==target.y)
	else:
		chord = history.duplicate()
		while chord.size()<3: chord.append([0,2,5][chord.size()])
		_chord_beat()

func light_note(id: int) -> void:
	target = FloorArt.KEYS[id]
	board.lit = id
	board.queue_redraw()
	boss.rig.tint = FloorArt.KEY_COLORS[id]
	boss.rig.payload = id
	message = ["RED • HAMMER","ORANGE • GLISSANDO","BLUE • CROSS","PURPLE • ECHO","GREEN • HOLD","PINK • DUET"][id]

func _chord_beat() -> void:
	light_note(chord[beat])
	message = "FINAL CHORD   %d / 3"%(beat+1)
	mask(func(x,_y): return x==target.x)

func _impact() -> void:
	if active=="gliss" and not ghost:
		var x := beat if boss.sequence%4<2 else 8-beat
		marked.assign([Vector2i(x,target.y)])
		if tile(hero) in marked and not boss.struck.has("row"):
			strike()
			boss.struck.row = true
		if beat<8:
			beat += 1
			arm(.32)
			marked.append(Vector2i(beat if boss.sequence%4<2 else 8-beat,target.y))
			return
	else: strike(MOVES[active][1]*.5 if ghost and beat==1 else -1.)
	if active=="chord" and beat<2:
		beat += 1
		arm(1.4)
		_chord_beat()
		return
	if (active=="echo" or ghost) and beat==0:
		beat = 1
		arm(1.1)
		marked.append(target)
		ghost = false if active=="echo" else ghost
		return
	if active=="rest" and tile(hero)==target:
		for t in board.disabled: board.disabled[t] -= 1.
	ghost = false
	board.lit = pending
	board.queue_redraw()
	if pressed and jam and pending<0:
		jam = false
		expose(1.6,1.25)
	else: finish()

func _effects(f: float) -> void:
	if active=="chord":
		for i in 3:
			var p := to_local(boss.global_position)+Vector2(-60+60*i,105)
			draw_circle(p,24,FloorArt.KEY_COLORS[chord[i]])
			caption(p+Vector2(0,8),str(FloorArt.KEYS[chord[i]].x+1),Color.WHITE)
	if active=="rest": paint_tile(target,MINT,false,f)
	if active in NOTES:
		var p := FloorArt.pos(target)
		draw_dashed_line(to_local(boss.global_position),p,boss.rig.tint,6,20)
		caption(p-Vector2(0,100*(1-f)),"♫",boss.rig.tint)
