extends "res://scripts/npc_wander.gd"
## Uses the ordinary NPC hit, status, navigation and elimination paths.
## The rig and damage windows share one clock, including Freeze Frame.
const Arenas = preload("res://scripts/map/boss_cells.gd")
const RGB = preload("res://scripts/rgb01_rig.gd")
const Prism = preload("res://scripts/prism_rig.gd")
const ROTATIONS := {
	"sold_out":["cannon","jet","syrup","cannon","coins","tip"],
	"rummage":["lid","hop","fan","magnet","hop","garbage"],
	"crescendo":["sweep","hammer","sweep","gliss","sweep","cross","sweep","echo","sweep","rest","sweep","duet"],
	"toxolotl":["acid","tail","mine","acid","breach"],
	"pinch":["drop","grab","snap","rush","grab","spill"],
	"madame_static":["scan","whip","channel","dead_air","pattern","whip"],
	"rampage":["slam","shield","punch","overdrive","slam","punch"],
	"prism":["mirror","bass","spotlight","lasers","vinyl","pulse"],
	"rgb01":["bite","mortar","breath","sweep","dive","nest","siphon"]
}
const RANGES := {"slam":194,"punch":280,"shield":510,"overdrive":900,"bite":131,
	"sweep":153,"breath":295,"mortar":260,"pulse":327,"vinyl":310,"lasers":257,
	"bass":260,"nest":250,"siphon":660,"dive":660,"mirror":350,"spotlight":750}
const HEALTH := {"rampage":3600., "prism":4800., "rgb01":5000., "pinch":3800., "madame_static":4600.,
	"sold_out":3950., "rummage":3500., "crescendo":4700., "toxolotl":5050.}
const ENCOUNTERS := {
	"sold_out":[155,449.,174.,preload("res://scripts/run/sold_out_fight.gd")],
	"rummage":[245,281.,125.,preload("res://scripts/run/rummage_fight.gd")],
	"crescendo":[185,310.,236.,preload("res://scripts/run/crescendo_fight.gd")],
	"toxolotl":[210,235.,196.,preload("res://scripts/run/toxolotl_fight.gd")],
}
const ABILITY_RATE := 2.0
const ULTIMATE_THRESHOLDS := {"rampage":[], "prism":[.60,.30], "rgb01":[.50,.25],
	"sold_out":[.65,.30],"rummage":[.65,.30],"crescendo":[.65,.30],"toxolotl":[.65,.30],
	"pinch":[.65,.30], "madame_static":[.60,.30]}
var arcade
const PRISM_DAMAGE_MULT := 1.4
const ISO := Vector2(1.,.48)
# Follow the rig clock so interruptions cancel any remaining beats.
# Cue, first beat, interval, count.
const BEATS := {
	"slam":["rampage_crush",.72,0,1], "punch":["rampage_hit",1.18,0,1],
	"bite":["rgb01_snap",.32,0,1], "dive":["rgb01_dive_pass",.36,1.2,3],
	"mortar":["rgb01_impact",RGB.MORTAR_IMPACT,.29,3], "nest":["rgb01_crystal",1.,.07,5],
	"meltdown":["rgb01_roar",.55,.70,4], "breath":["rgb01_roar",2.,.67,3],
	"bass":["prism_kick",.58,.63,3], "spotlight":["prism_flash",3.5,0,1],
	"lasers":["prism_ray",.8,.6,9], "mirror":["prism_volley",.39,Prism.VOLLEY,3],
	"pulse":["prism_volley",.39,0,1]
}
var sound_index := 0
var boss_id: String
var rig
var cooldown := 1.4 / ABILITY_RATE
var sequence := 0
var ultimates_used := 0
var aim := Vector2.DOWN
var struck := {}
var source: Node2D
var start_hp := 0.
var arena: Node2D
var bonus_scrap := 35
var mirror_volley := 0


func _buff_drop_chance() -> float:
	return 0.0


func setup(id: String, room: Node2D) -> void:
	arena = room
	boss_id = id
	if arena.has_node("Stage"):
		arena.get_node("Stage").boss = self
	if id == "prism":
		cooldown = 1.2 / ABILITY_RATE
	display_name = Arenas.SPECS[id][0]
	max_health = HEALTH[id]*Run.enemy_health_mult()
	respawn_time = 0
	drop_chance = 0
	use_artist_colors = true
	is_elite = true
	chase_speed = 228 if id == "rampage" else 262
	nameplate_height = {"rampage":335.,"prism":219.,"rgb01":256.,"pinch":239.,"madame_static":324.}.get(id,0.)
	if id in ENCOUNTERS:
		chase_speed = ENCOUNTERS[id][0]
		nameplate_height = ENCOUNTERS[id][1]
		if arena.has_node("EncoreFloor"):
			arcade = ENCOUNTERS[id][3].new()
			arena.add_child(arcade)
			arcade.bind_boss(self,arena.get_node("EncoreFloor"))
	if id in ["pinch","madame_static"]:
		chase_speed = 205 if id=="pinch" else 250
		if arena.has_node("ArcadeFloor"):
			arcade = preload("res://scripts/run/arcade_attacks.gd").new()
			arena.add_child(arcade)
			arcade.bind_boss(self,arena.get_node("ArcadeFloor"))
	motion_mode = MOTION_MODE_FLOATING
	collision_mask = 17
	rig = Arenas.RIGS[id].instantiate()
	rig.name = "Sprite"
	add_child(rig)
	var feet := CollisionShape2D.new()
	feet.name = "FeetCollision"
	feet.shape = CircleShape2D.new()
	feet.shape.radius = 34
	feet.scale.y = .5
	add_child(feet)
	var width: float = ENCOUNTERS[id][2] if id in ENCOUNTERS else {"rampage":220., "prism":92., "rgb01":143.,"pinch":184.,"madame_static":133.}[id]
	for layer in [2,8]:
		var area := Area2D.new()
		area.name = "Hitbox" if layer == 2 else "FeetHitbox"
		area.collision_layer = layer
		area.collision_mask = 0
		area.monitoring = false
		var shape := CollisionShape2D.new()
		shape.name = "Shape"
		var box := RectangleShape2D.new()
		box.size = Vector2(width,nameplate_height-50 if layer == 2 else 56.)
		shape.shape = box
		shape.position.y = -box.size.y*.5 if layer == 2 else 0.
		area.add_child(shape)
		add_child(area)


func _ready() -> void:
	# A rig added before the arena enters the tree enables its idle callback
	# on entry. Advance it only from the same tick as the damage windows.
	rig.set_process(false)
	super._ready()
	_set_state(State.CHASE)
	facing = "s"


func _update_animation(delta: float) -> void:
	_update_hit_feedback(delta)
	if dead and rig.action != "defeat":
		rig.play_action("defeat",facing)
	# Damage windows read rig.elapsed. Keep ordinary movement and defeat at normal speed.
	var casting: bool = rig.action not in ["idle","walk","defeat"]
	# Arcade timings are authored in real seconds at the current combat pace.
	rig._process(delta * ABILITY_RATE if casting and not arcade else delta)


func light_hit(_colour: String, _light: Node) -> Variant:
	# Bosses have their own abilities. Ordinary light buffs do not apply.
	return null


func hit(damage: float, point: Vector2, direction: Vector2, info := {}) -> void:
	if not dead and boss_id in ENCOUNTERS and is_instance_valid(arcade):
		damage *= arcade.receive_hit(damage)
	if is_instance_valid(arcade) and rig.action in ["jam","mute"]:
		damage *= 1.30 if boss_id=="pinch" else 1.25
	if rig.action == "shield" and rig.elapsed > .27 and rig.elapsed < 2.1:
		if (-direction/ISO).normalized().dot(aim) > .32:
			damage *= .1
			info = info.duplicate()
			info.blocked = true
	super.hit(damage,point,direction,info)


func _on_eliminated() -> void:
	if boss_id in ENCOUNTERS and is_instance_valid(arcade):
		arcade.clear_fight()
	super._on_eliminated()


func _cast(move: String) -> void:
	struck.clear()
	mirror_volley = 0
	start_hp = health
	aim = Vector2.RIGHT.rotated(DIRECTIONS.find(facing)*PI/4.)
	rig.play_action(move,facing)
	sound_index = 0
	EnemyAudio.play(self,boss_id+"_"+move,EnemyAudio.Lane.BOSS)
	if move == "blackout":
		for lamp in _lamps():
			lamp.switch_off(Prism.LENGTH.blackout)
		var hero = get_tree().get_first_node_in_group("player")
		if hero and hero.abilities:
			hero.abilities.disrupt_augments(2.)
	if boss_id == "prism":
		cooldown = .25 if health < max_health*.35 else .45
	else:
		cooldown = .45 if health < max_health*.35 else .82
	cooldown /= ABILITY_RATE


func _ultimate_ready() -> bool:
	var thresholds: Array = ULTIMATE_THRESHOLDS[boss_id]
	return ultimates_used < thresholds.size() and health <= max_health * thresholds[ultimates_used]


func _chase(delta: float) -> void:
	if not is_instance_valid(player) or player.dead:
		return
	velocity = Vector2.ZERO
	if arcade:
		arcade.tick(delta)
		return
	var offset := (player.global_position-global_position)/ISO
	if rig.action not in ["idle","walk"]:
		_attack_tick(offset)
		return
	cooldown -= delta
	var pattern: Array = ROTATIONS[boss_id]
	var move: String = pattern[sequence%pattern.size()]
	if _ultimate_ready():
		move = "blackout" if boss_id == "prism" else "meltdown"
	if has_meta("rehearse"): move = get_meta("rehearse")
	var reach: float = RANGES.get(move,280.)
	var same_floor := absf(player.height-height) < 40
	if offset.length() > reach or not same_floor:
		_move_to(player.global_position,chase_speed,delta,player.on_piece)
		rig.facing = facing
		rig.action = "walk"
		return
	_face(offset)
	rig.action = "idle"
	rig.facing = facing
	if cooldown > 0:
		return
	if move in ["blackout","meltdown"]:
		ultimates_used += 1
	else:
		sequence += 1
	if move == "siphon":
		source = null
		for lamp in _lamps():
			if lamp.is_lit() and (not source or global_position.distance_to(lamp.global_position) < global_position.distance_to(source.global_position)):
				source = lamp
		if not source:
			move = "mortar"
		else:
			rig.siphon_target = rig.to_local(source.global_position)
	_cast(move)


func _lamps() -> Array:
	return get_tree().get_nodes_in_group("light_fixture").filter(func(n): return arena.is_ancestor_of(n))


func _protected_target() -> bool:
	# Holograms attract attacks but cannot receive a player's debuffs.
	return player.is_in_group("decoy") or (player.is_in_group("player") and player.invulnerable > 0)


func _above_wave(lift: float) -> bool:
	return player.is_in_group("player") and player._vault_lift >= lift


func _strike(key: Variant, damage: float, kind := "melee", push := 0.) -> void:
	if struck.has(key) or _protected_target() or absf(player.height-height) > 48:
		return
	struck[key] = true
	var dir := player.global_position-global_position
	if boss_id == "prism":
		damage *= PRISM_DAMAGE_MULT
	var info := {"kind":kind,"attacker":self,"knockback":push}
	if rig.action == "spotlight":
		info.spotlight_slow = .30
	player.hit(damage*Run.enemy_damage_mult(),player.global_position-Vector2(0,player.height+83),
		dir.normalized(),info)


func _attack_tick(offset: Vector2) -> void:
	var t: float = rig.elapsed
	if BEATS.has(rig.action):
		var beat: Array = BEATS[rig.action]
		if sound_index < beat[3] and t >= beat[1]+sound_index*beat[2]:
			sound_index += 1
			EnemyAudio.play(self,beat[0],EnemyAudio.Lane.BOSS,.04)
	# Lock the direction at the start of each crystal windup, before the pulse fires.
	if rig.action == "mirror" and int(t / Prism.VOLLEY) > mirror_volley:
		mirror_volley = int(t / Prism.VOLLEY)
		_face(offset)
		aim = Vector2.RIGHT.rotated(DIRECTIONS.find(facing)*PI/4.)
		rig.facing = facing
	var p: Vector2 = offset/rig.scale.x
	var along := p.dot(aim)
	var across := absf(p.cross(aim))
	match rig.action:
		"slam":
			if t >= .72 and t < .94 and p.distance_to(aim*145) < 157:
				_strike(0,22,"melee",240)
		"shield","overdrive":
			if offset.length() > 109:
				var speed := 430. if rig.action == "overdrive" else 116.
				_move_to(player.global_position,speed * ABILITY_RATE,get_physics_process_delta_time(),player.on_piece)
				rig.facing = facing
				aim = Vector2.RIGHT.rotated(DIRECTIONS.find(facing)*PI/4.)
		"punch":
			if t >= 1.18 and t < 1.49 and along > 0 and along < 332 and across < 109:
				_strike(0,36,"melee",440)
		"bite":
			if t > .32 and t < .51 and along > 0 and p.length() < 215:
				_strike(0,14,"melee",140)
		"sweep":
			if t > .35 and t < .87 and p.length() < 226 and not _above_wave(22):
				_strike(0,11,"melee",320)
		"dive":
			var beat := fmod(t,1.2)
			if beat < .26:
				_face(offset)
				aim = Vector2.RIGHT.rotated(DIRECTIONS.find(facing)*PI/4.)
				rig.facing = facing
			elif beat > .36 and beat < .91:
				velocity = aim*ISO*920*ABILITY_RATE*Pace.MOVEMENT*_speed_mult()
				_keep_off_ledges(get_physics_process_delta_time())
				move_and_slide()
				_update_height()
				if offset.length() < 124:
					_strike(int(t/1.2),14,"melee",170)
		"siphon":
			if not is_instance_valid(source) or not source.is_lit() or start_hp-health > max_health*.04:
				rig.play_action("idle",facing)
				cooldown = 1.6 / ABILITY_RATE
			elif t > 2.35 and not struck.has(0):
				struck[0] = true
				source.switch_off(7)
				EnemyAudio.play(self,"rgb01_drain",EnemyAudio.Lane.BOSS)
				health = minf(max_health,health+max_health*.055)
				nameplate.health = health
		_:
			_hazards(p,t)


# Ground positions use the same unprojected space as the rig's floor effects.
func _hazards(p: Vector2,t: float) -> void:
	var distance := p.length()
	var handed := -1. if facing.contains("w") else 1.
	match rig.action:
		"breath","meltdown":
			var normal: bool = rig.action == "breath"
			var phase := (t-2.)/2. if normal else (t-.55)/2.45
			var angle := lerpf(-PI/3,PI/3,phase)*handed if normal else TAU*phase
			if phase <= 0 or phase >= 1 or distance > 410 or absf(aim.rotated(angle).angle_to(p)) > .33:
				return
			if not struck.has(0) and not _protected_target() and absf(player.height-height) < 48:
				_strike(0,9,"beam")
				for hue in ["red","orange","green","blue","purple"]:
					player.light_hit(hue,null)
		"mortar":
			for i in 3:
				if t<=RGB.MORTAR_IMPACT+i*.29 or struck.has(i): continue
				var target := aim.rotated((i-1)*.46)*306.
				if not struck.has(i+10):
					struck[i+10] = true
					var street := get_tree().get_first_node_in_group("street_terrain")
					if street and street.reactions.redirect_mortar(self,global_position+target*ISO*rig.scale.x):
						struck[i] = true
						if dead: return
						continue
				if p.distance_to(target) < 81:
					_strike(i,12,"explosive")
		"nest":
			for i in 5:
				if t > 1.+i*.07 and p.distance_to(Vector2.RIGHT.rotated(TAU*i/5+.32)*258) < 84:
					_strike(i,10,"explosive")
		"bass":
			for i in 3:
				var phase := (t-.58-i*.63)/Prism.BASS_TRAVEL
				if phase > 0 and phase < 1 and absf(distance-phase*Prism.BASS_RADIUS) < 36 and not _above_wave(20):
					_strike(i,16 if i==2 else 10,"explosive",360 if i==2 else 260)
		"lasers":
			if t > .8 and distance < Prism.LASER_RADIUS:
				for i in Prism.LASER_COUNT:
					if absf(p.cross(Prism.laser_direction(i,t))) < 27:
						_strike(int(t*3),4,"beam")
		"spotlight":
			if t < 3:
				rig.spotlight_target = p*ISO
			elif t > 3.5 and (p-rig.spotlight_target/ISO).length() < Prism.SPOT_RADIUS:
				_strike(int(t*2),20 if t < 3.9 else 5,"beam")
		"blackout":
			var at := p*ISO
			var x := roundi((at.x/49+at.y/23)*.5)
			var y := roundi((at.y/23-at.x/49)*.5)
			if t > .55 and absi(x)<=5 and absi(y)<=5 and posmod(x+y-int(t*4),4)==0:
				_strike(int(t),9,"beam")
		"vinyl":
			var phase := (t-.29)/Prism.VINYL_FLIGHT
			var center := aim*(30+385*sin(PI*phase))-aim.orthogonal()*84
			if phase > 0 and phase < 1 and p.distance_to(center) < 83:
				_strike(int(phase*2),12,"bullet")
		"pulse","mirror":
			var phase := fmod(t,Prism.VOLLEY)-.39
			if phase <= 0:
				return
			var origins := [Vector2.ZERO]
			for echo in rig.copies:
				origins.append(echo.position/ISO)
			for origin in origins:
				for i in 3:
					var point: Vector2 = origin+aim.orthogonal()*70+aim*35+aim.rotated((i-1)*.48)*phase*Prism.PULSE_SPEED
					if p.distance_to(point) < 64:
						_strike(int(t/Prism.VOLLEY),11 if origin==Vector2.ZERO else 6,"bullet")
