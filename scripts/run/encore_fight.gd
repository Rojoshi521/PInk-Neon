extends Node2D
## One set of locked tiles drives both tells and impacts. Scene owns all hazards.
const FloorArt = preload("res://scripts/map/encore_floor.gd")
const RED := Color("ff3659")
const MINT := Color("4fffc6")
const INK := Color("161024")
const NONE := Vector2i(-1,-1)
const MOVES := {
	# Tell, damage, recovery, audio cue, damage channel
	"cannon":[1.2,13,.4,"rgb01_mortar","bullet"],"jet":[1.5,10,.5,"rgb01_breath","beam"],
	"syrup":[1.3,8,.5,"prism_spotlight","explosive"],"coins":[1.4,12,.45,"prism_mirror","bullet"],
	"tip":[1.8,26,2.4,"rampage_slam","melee"],"surge":[1.6,12,.4,"rgb01_breath","beam"],
	"six_pack":[1.5,0,3.,"prism_bass","melee"],
	"lid":[1.25,12,.55,"prism_vinyl","bullet"],"hop":[1.4,14,.55,"rgb01_dive","melee"],
	"fan":[1.45,15,.65,"rgb01_sweep","melee"],"magnet":[1.6,13,.65,"prism_pulse","melee"],
	"garbage":[1.4,10,.6,"rgb01_nest","hazard"],"dive":[1.6,12,2.4,"rgb01_dive","bullet"],
	"hammer":[1.25,19,.45,"rampage_slam","melee"],"gliss":[1.4,13,.5,"prism_lasers","beam"],
	"cross":[1.55,15,.55,"prism_pulse","beam"],"echo":[1.2,11,.4,"prism_mirror","beam"],
	"rest":[1.4,14,.55,"prism_bass","explosive"],"duet":[1.35,12,.5,"prism_vinyl","beam"],
	"sweep":[1.35,14,.6,"prism_lasers","beam"],"chord":[1.8,16,1.5,"prism_blackout","beam"],
	"acid":[1.5,13,.5,"rgb01_mortar","explosive"],"tail":[1.65,16,.65,"rgb01_sweep","melee"],
	"mine":[1.6,12,.5,"rgb01_nest","explosive"],"breach":[1.5,20,1.5,"rgb01_dive","melee"],
	"undertow":[1.5,12,.6,"prism_bass","hazard"],"regen":[4.5,0,.8,"rgb01_siphon","hazard"]
}
var boss
var board
var hero
var active := ""
var marked: Array[Vector2i] = []
var target := Vector2i.ZERO
var origin := Vector2i.ZERO
var direction := Vector2i.DOWN
var warning := 0.
var remaining := 0.
var beat := 0
var upper := false
var vulnerability := 0.
var bonus := 1.
var zones := []
var summons := []
var flashes := []
var flash_timer := 0.
var special := ""
var message := ""
var previous_ultimate := false
var low := false
var hazard_cd := 0.

func bind_boss(actor,paint) -> void:
	boss = actor
	board = paint
	position = paint.position
	z_index = -5
	boss.tree_exiting.connect(clear_fight)

func clear_fight() -> void:
	hide()
	for npc in summons:
		if is_instance_valid(npc): npc.queue_free()
	summons.clear()
	zones.clear()
	if is_instance_valid(board):
		board.disabled.clear()
		board.lit = -1
		board.queue_redraw()

func receive_hit(_amount: float) -> float:
	return bonus if vulnerability>0 else 1.

func tile(actor: Node2D) -> Vector2i:
	return tile_at(actor.global_position)

func tile_at(p: Vector2) -> Vector2i:
	return FloorArt.tile(to_local(p)).clamp(Vector2i.ZERO,Vector2i(8,8))

func summon(kind: int,t: Vector2i,delay: float):
	var add := preload("res://scripts/run/soda_enemy.gd").new()
	add.setup(self,kind,delay)
	add.position = boss.get_parent().to_local(world(t))
	boss.get_parent().add_child(add)
	summons.append(add)
	return add

func world(t: Vector2i) -> Vector2:
	return to_global(FloorArt.pos(t))

func move_boss(t: Vector2i) -> void:
	boss.global_position = world(t)
	boss.velocity = Vector2.ZERO
	boss.reset_physics_interpolation()

func tick(dt: float) -> void:
	hero = boss.player
	low = boss.health < boss.max_health*.5
	boss.rig.damaged = low
	flash_timer -= dt
	hazard_cd -= dt
	vulnerability -= dt
	summons = summons.filter(func(n): return is_instance_valid(n) and not n.dead and not n.is_queued_for_deletion())
	_update_zones(dt)
	_passive(dt)
	queue_redraw()
	if active!="":
		remaining -= dt
		_cast_tick(dt)
		if active!="" and remaining<=0: _impact()
		return
	boss.cooldown -= dt
	if boss.cooldown>0:
		if boss.rig.action in ["idle","walk"]: _approach(dt)
		return
	var move: String = boss.get_meta("rehearse") if boss.has_meta("rehearse") else _next_move()
	if move!="": begin(move)
	elif boss.rig.action=="walk": boss.rig.play_action("idle",boss.facing)

func _approach(dt: float) -> void:
	var offset: Vector2 = (hero.global_position-boss.global_position)/boss.ISO
	boss._face(offset)
	if offset.length()>310:
		boss._move_to(hero.global_position,boss.chase_speed,dt,hero.on_piece)
		boss.rig.action = "walk"
	else:
		boss.rig.action = "idle"
	boss.rig.facing = boss.facing

func _next_move() -> String:
	if boss._ultimate_ready() and not previous_ultimate:
		boss.ultimates_used += 1
		previous_ultimate = true
		return special
	previous_ultimate = false
	var moves: Array = boss.ROTATIONS[boss.boss_id]
	var move: String = moves[boss.sequence%moves.size()]
	boss.sequence += 1
	return move

func begin(move: String) -> void:
	hero = boss.player
	active = move
	beat = 0
	origin = tile(boss)
	target = tile(hero)
	var d := target-origin
	direction = Vector2i(signi(d.x),0) if absi(d.x)>absi(d.y) else Vector2i(0,signi(d.y))
	if direction==Vector2i.ZERO: direction = Vector2i.DOWN
	boss._face((hero.global_position-boss.global_position)/boss.ISO)
	boss.struck.clear()
	boss.rig.play_action(move,boss.facing)
	upper = false
	EnemyAudio.play(boss,MOVES[move][3],EnemyAudio.Lane.BOSS)
	arm(MOVES[move][0])
	_start()
	queue_redraw()

func arm(seconds: float) -> void:
	warning = seconds
	remaining = seconds
	boss.rig.cue = boss.rig.elapsed+seconds
	marked.clear()
	message = active.replace("_"," ").to_upper()

func finish(recover := -1.) -> void:
	boss.cooldown = recover if recover>=0 else MOVES[active][2]
	boss.rig.duration = boss.rig.elapsed+minf(boss.cooldown,.29)
	active = ""
	message = ""
	marked.clear()

func expose(seconds: float,mult: float,state := "stun") -> void:
	if active!="": finish(seconds)
	boss.cooldown = seconds
	boss.rig.play_action(state,boss.facing)
	boss.rig.duration = seconds
	vulnerability = seconds
	bonus = mult

func mask(predicate: Callable) -> void:
	for x in 9:
		for y in 9:
			if predicate.call(x,y): marked.append(Vector2i(x,y))

func deal(dmg: float,kind: String,push := 0.) -> void:
	if dmg<=0 or boss._protected_target() or hero.dead: return
	hero.hit(dmg*Run.enemy_damage_mult(),hero.global_position-Vector2(0,hero.height+83),
		boss.global_position.direction_to(hero.global_position),{"attacker":boss,"kind":kind,"knockback":push,"move":active})

func strike(amount := -1.,push := 0.) -> void:
	var data: Array = MOVES[active]
	flashes = marked.duplicate()
	flash_timer = .19
	EnemyAudio.play(boss,"rampage_hit" if data[4]=="melee" else "prism_ray",EnemyAudio.Lane.BOSS)
	if tile(hero) in marked and (hero.height>27)==upper:
		deal(amount if amount>=0 else data[1],data[4],push)

func zone(t: Vector2i,kind: String,seconds: float,raised := false) -> void:
	zones.append({"tile":t,"kind":kind,"left":seconds,"upper":raised,"hit":false})

func _update_zones(dt: float) -> void:
	for z in zones.duplicate():
		z.left -= dt
		if z.left<=0:
			zones.erase(z)
			continue
		if tile(hero)!=z.tile or z.upper!=(hero.height>27) or boss._protected_target(): continue
		match z.kind:
			"acid":
				if hazard_cd<=0:
					hazard_cd = .75
					deal(4,"hazard")
			"syrup": hero._start_debuff("slow",.6,.2)
			"garbage":
				if not z.hit:
					z.hit = true
					deal(10,"hazard")

func _passive(_dt: float) -> void: pass
func _start() -> void: pass
func _cast_tick(_dt: float) -> void: pass
func _impact() -> void:
	strike()
	finish()

func paint_tile(t: Vector2i,c: Color,raised := false,ratio := 1.) -> void:
	var p := FloorArt.pos(t)-Vector2(0,54 if raised else 0)
	draw_colored_polygon(FloorArt.diamond(p,.96),Color(c,.42))
	draw_polyline(FloorArt.diamond(p,.96),c,5,true)
	draw_polyline(FloorArt.diamond(p,.08+ratio*.84),Color.WHITE,3,true)

func caption(p: Vector2,s: String,c: Color) -> void:
	var f := ThemeDB.fallback_font
	draw_string_outline(f,p-Vector2(180,0),s,HORIZONTAL_ALIGNMENT_CENTER,360,24,7,INK)
	draw_string(f,p-Vector2(180,0),s,HORIZONTAL_ALIGNMENT_CENTER,360,24,c)

func _draw() -> void:
	if not is_instance_valid(boss) or boss.dead: return
	for z in zones:
		var col: Color = {"acid":FloorArt.LIME,"garbage":Color("a8984b"),"syrup":FloorArt.GOLD}[z.kind]
		paint_tile(z.tile,col,z.upper,z.left*.23)
	if flash_timer>0:
		for t in flashes: draw_colored_polygon(FloorArt.diamond(FloorArt.pos(t)-Vector2(0,54 if upper else 0),.95),Color(Color.WHITE,flash_timer*3))
	if active!="":
		var progress := clampf(1.-remaining/warning,0,1)
		for t in marked: paint_tile(t,RED,upper,progress)
		_effects(progress)
	if vulnerability>0:
		caption(to_local(boss.global_position)+Vector2(0,69),"EXPOSED  +%d%%"%roundi((bonus-1)*100),MINT)
	elif message!="":
		caption(to_local(boss.global_position)+Vector2(0,65),message,Color.WHITE)

func _effects(_progress: float) -> void: pass
