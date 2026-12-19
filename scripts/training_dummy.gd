extends "res://scripts/npc_wander.gd"
## Use the regular enemy hit path, including passive procs, crits and debuffs.
signal scored(damage: float, info: Dictionary)

var elapsed := 0.
var impact := 0.
var tilt := 0.
var origin: Vector2
var disabled := false
var started := -1.
var config: Dictionary
const CYAN := Color("49edff")
const PINK := Color("ff3183")
const INK := Color("0d0a18")


func _ready() -> void:
	super()
	nameplate.hide()
	state = State.CHASE
	origin = position
	config = Run.training.cfg
	armor = config.armor*.01
	shield = config.shield
	is_elite = config.resist>0
	if config.hp>0:
		max_health = config.hp
		health = max_health

func hit(damage: float, point: Vector2, direction: Vector2, info := {}):
	if disabled: return
	if info.has("practice_aim") and info.practice_aim.distance_to(global_position+Vector2(0,-92))<=32. and not info.get("crit",false):
		# Aim drills must be repeatable regardless of the rider's base crit chance.
		info = info.duplicate()
		info.crit = true
		var actor = Run.training.room.player
		damage *= actor.crit_multiplier*Run.mult("crit_dmg")
	if started<0.: started = elapsed
	super.hit(damage*[1.,.8,.55][config.resist],point,direction,info)


func _physics_process(delta: float) -> void:
	elapsed += delta
	if not disabled and frozen_time<=0.:
		if config.motion==1: position.y = clampf(origin.y+155*sin(elapsed*2.3),405.,810.)
		if config.motion==2: position = (origin+Vector2(cos(elapsed*2.)*175,sin(elapsed*4.)*110)).clamp(Vector2(150,410),Vector2(1210,810))
	armor_break_timer = maxf(0.,armor_break_timer-delta)
	impact = maxf(0.,impact-delta*6.)
	weak_timer = maxf(0.,weak_timer-delta)
	mark_timer = maxf(0.,mark_timer-delta)
	frozen_time = maxf(0.,frozen_time-delta)
	_update_augment_marks(delta)
	queue_redraw()


func _after_player_hit(damage: float, info: Dictionary, p: Node) -> void:
	# Refill before any nested follow-up hit can trigger an elimination.
	if config.hp==0: health = max_health
	elif health<=0.:
		get_parent().get_node("HUD/Breakdown").ttk = maxf(0.,elapsed-started)
		started = -1.
		health = max_health
		shield = config.shield
		disabled = not config.regen
		if disabled:
			modulate.a = .25
			dead = true
	impact = 1.
	tilt = signf(global_position.x-p.global_position.x) if p else 1.
	scored.emit(damage,info)
	super(damage,info,p)


func _plate(at: Vector2, extent: Vector2, tint: Color) -> void:
	var rect := Rect2(at-extent*.5,extent)
	draw_rect(rect.grow(4),INK)
	draw_rect(rect,tint)
	draw_line(rect.position,Vector2(rect.end.x,rect.position.y),tint.lightened(.35),3.)
	draw_line(Vector2(rect.position.x,rect.end.y),rect.end,tint.darkened(.45),5.)


func _draw() -> void:
	if config.hp or shield:
		draw_rect(Rect2(-68,-216,136,12),INK)
		draw_rect(Rect2(-65,-213,130*health/max_health,6),PINK)
		if shield: draw_rect(Rect2(-65,-223,130*shield/maxf(1.,config.shield),6),CYAN)
	var glow := CYAN.lerp(Color.WHITE,impact)
	var steel := Color("384665").lerp(Color("fff3ff"),impact*.72)
	draw_set_transform(Vector2.ZERO,0,Vector2(1,.42))
	draw_circle(Vector2.ZERO,83,Color("070616ac"))
	draw_circle(Vector2.ZERO,68,INK)
	draw_arc(Vector2.ZERO,63,0,TAU,40,glow,4)
	draw_circle(Vector2.ZERO,52,Color("293349"))
	draw_set_transform(Vector2(0,-5),tilt*impact*sin(impact*PI)*.16)
	_plate(Vector2(0,-35),Vector2(25,69),Color("59617b"))
	for y in [14,24,34]: draw_line(Vector2(-12,-y),Vector2(12,-y),INK,4)
	_plate(Vector2(0,-91),Vector2(82,83),steel)
	for side in [-1,1]:
		_plate(Vector2(side*54,-108),Vector2(21,44),steel)
		draw_line(Vector2(side*54,-121),Vector2(side*54,-100),glow,5)
	_plate(Vector2(0,-158),Vector2(60,38),steel)
	_plate(Vector2(0,-158),Vector2(52,16),INK)
	draw_line(Vector2(-18,-158),Vector2(18,-158),glow,6)
	var center := Vector2(0,-92)
	draw_circle(center,35,INK)
	var ring := (Color("ffcc43") if config.trial==0 else PINK).lerp(Color.WHITE,impact)
	for r in [28,16]: draw_arc(center,r,0,TAU,36,ring,5)
	draw_circle(center,6,Color.WHITE)
	if impact>0:
		draw_arc(center,36+(1.-impact)*36,0,TAU,40,Color(ring,impact),3)
	draw_set_transform(Vector2.ZERO,0)
	var c := Color(CYAN,.65+.3*sin(elapsed*3.))
	for side in [-1,1]:
		draw_line(Vector2(77*side,-191),Vector2(77*side,-164),c,3)
		draw_line(Vector2(77*side,-191),Vector2(54*side,-191),c,3)
