extends "res://tests/sim/balance_bot.gd"
## Four decision policies, all using the same player, resources and collision rules.
const LEVELS = ["Beginner","Average","Advanced","Expert"]
var rank := 0
var decision := 0.
var switch_delay := 0.
var dodge_delay := 0.
var drought := 0.
var last_damage := 0.
var unlocks := 0
var dodges := 0

func visit(_hub,machine,_kind):
	# Keep optional station encounters out of the comparison.
	visited[machine.get_instance_id()] = true

func _physics_process(delta):
	if director.unlocks.visible:
		_release_all()
		unlocks += 1
		director.unlocks.action.pressed.emit()
		return
	var p = director.picker
	if is_instance_valid(p):
		_release_all()
		if p.is_queued_for_deletion(): return
		if p.has_method("_cards"):
			p.choose(0 if p.incoming.is_empty() else 9)
			return
		if p.get_script() == director.ChipPicker:
			for child in p.get_children():
				if child.has_method("_cards"):
					child.choose(9)
					return
			if p._asking_ability or p._reveal or p.choices.is_empty():
				p.choose(0)
				return
			if p.gold_id != "" and rank >= 2:
				p.choose(p.choices.size())
				return
			if rank >= 2:
				var best := -INF
				var pick := 0
				for i in p.choices.size():
					var id = p.choices[i]
					var col = run.ChipDB.get_chip(id).color
					var pts = run.synergy_points(col)
					var value := rng.randf()
					if col in ["red","green","blue"]: value += 1.
					if col == "corrupted": value -= 2.
					if pts < 12: value += float(pts % 3) * 1.25
					if rank == 3 and id in ["gunsmith","trigger_finger","vampire","barrier","quickloader","marksman"]: value += 1.6
					if value > best:
						best = value
						pick = i
				p.choose(pick)
				return
	super(delta)

func _fight(delta: float) -> void:
	Input.action_release("dash")
	decision -= delta
	switch_delay -= delta
	dodge_delay -= delta
	_ability_t -= delta
	_strafe_t -= delta
	drought = drought+delta if audit.outgoing == last_damage else 0.
	last_damage = audit.outgoing
	if decision > 0.:
		if Input.is_action_pressed("fire") and player.weapon()=="pistol": Input.action_release("fire")
		return
	var tick: float = [.35,.2,.1,.05][rank]
	decision = tick - .001
	var pos = player.global_position
	var target = null
	var nearest = null
	var near := INF
	var best := INF
	var hero = run.character
	var ranged: bool = hero != "hotwire"
	for e in director.alive:
		if not is_instance_valid(e) or e.get("dead")==true: continue
		var dist: float = pos.distance_to(e.global_position)
		if dist < near:
			near = dist
			nearest = e
		if dist > [940,1100,1360,1550][rank] or not _clear_shot(pos,e): continue
		var cost := dist
		if rank >= 2 and e.health < 45: cost *= .72
		if rank == 3 and e.get("boss_id") != null: cost *= .8
		if cost < best:
			target = e
			best = cost
	var visible := target != null
	if not visible: target = nearest
	if not target:
		_release_all()
		return
	var diff: Vector2 = target.global_position-pos
	var d := diff.length()
	var dir := diff.normalized()
	if rank >= 2 and hero=="protagonist" and switch_delay<=0. and visible:
		var slot := 1 if player.weapon_index==2 and d<900 and player.ammo.get("pistol",0)>0 else 2
		if slot != player.weapon_index:
			player.weapon_index = slot
			switch_delay = 1.65
	var lead := Vector2.ZERO
	if rank >= 2 and ranged and hero != "swarm" and target is CharacterBody2D:
		lead = target.velocity * minf(.38,d / 2560.) * (.65 if rank==2 else 1.)
	var err: float = [.145,.074,.032,.012][rank]
	var h = target.get("height")
	player.aim_override = pos + (diff+lead).rotated(rng.randf_range(-err,err)) - Vector2(0,100 + (h if h!=null else 0))
	if _strafe_t <= 0.:
		_strafe_t = rng.randf_range(.65,1.55)
		_strafe *= -1
	var reach: float = player.weapon_range()*range_factor
	var ideal: float = minf(reach*.78,{"photographer":900,"protagonist":620,"volt":420,"swarm":560,"hotwire":275,"highscore":480}[hero])
	var move := Vector2.ZERO
	if not visible or d > minf(ideal*1.28,reach*.94) or (drought>4 and d>160):
		move = _path_dir(target.global_position,tick,target.get("on_piece") if drought > 8.0 else null)
	elif d < ideal*.67:
		move = -dir
	elif rank > 0 or _strafe>0:
		move = dir.orthogonal()*_strafe
	if visible: Input.action_press("aim")
	else: Input.action_release("aim")
	_set_fire(visible and d < reach and (rank>0 or rng.randf()>.14))
	if rank >= 2 and near < 210 and ranged:
		move = (pos-nearest.global_position).normalized()
	var emergency := false
	if rank >= 2:
		for b in get_tree().get_nodes_in_group("enemy_bullet"):
			var to: Vector2 = pos-b.global_position-Vector2(0,b.height)
			var ahead := to.dot(b.direction)
			if ahead>0 and ahead < b.speed*.22 and absf(to.cross(b.direction))<55:
				move = b.direction.orthogonal() * (1 if b.direction.cross(to)>0 else -1)
				emergency = ahead < b.speed*.13
				break
	if rank>0 and dodge_delay<=0 and player.dash_charges>0 and player.dash_timer<=0 and (near < (155 if ranged else 96) or emergency):
		if not emergency: move = (pos-nearest.global_position).normalized()
		Input.action_press("dash")
		dodge_delay = [5.,2.3,1.25,.65][rank]
		dodges += int(emergency)
	_move(_unstick(move,tick))
	if _ability_t<=0 and visible and d < [500,650,750,820][rank]:
		_ability_t = [3.,1.35,.6,.28][rank]
		_use_one()
	if rank>=2 and player.abilities.overdrive_ready: player.abilities.try_overdrive()

