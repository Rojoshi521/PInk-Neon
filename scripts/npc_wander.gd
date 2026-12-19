extends CharacterBody2D
## A henchman.
##  - Patrols connected city cells in waves, otherwise wanders locally.
##  - If they SEE the player (in front of them, in range, not hidden behind a prop) they shout
##    "!", then hunt: run after the player, and once close, pull their pistol and close in
##    while aiming.
##  - If they lose sight of the player they go to where they last saw them, look around ("?"),
##    then give up and go back to wandering.
##  - With the pistol out and a clear view, they shoot at the player.
##  - Getting shot makes them hunt too, and gunshots nearby make them come and look.
##  - Crouching (sneaking) makes the player harder to spot.
## Paths around props come from the level's EnemyNavigation node.
## Has a name tag and health bar; bullets do damage, and at zero health they go down, then come
## back after a few seconds (handy while testing).

const Nameplate = preload("res://scripts/nameplate.gd")
const Pace = preload("res://scripts/pace.gd")
const DamageNumber = preload("res://scripts/effects/damage_number.gd")
const ImpactRules = preload("res://scripts/effects/impact_rules.gd")
const Bullet = preload("res://scripts/effects/bullet.gd")
const MuzzleFlash = preload("res://scripts/effects/muzzle_flash.gd")
const FloatText = preload("res://scripts/effects/float_text.gd")
const Walkable = preload("res://scripts/walkable.gd")

# Where the pistol's barrel tip is in each aiming pose, in pixels on the art's canvas
# (480 x 680, feet at x=240, y=550). Facing north the gun is hidden in front of him.
const MUZZLE := {"e": Vector2(422, 124), "ne": Vector2(377, 111), "se": Vector2(396, 165),
	"w": Vector2(67, 134), "nw": Vector2(100, 117), "sw": Vector2(115, 138),
	"s": Vector2(232, 185), "n": Vector2(240, 150)}
const ART_FEET := Vector2(240, 550)

@export var display_name: String = "Henchman"    ## Shown above their head.
@export var max_health: float = 120.0
@export var respawn_time: float = 4.0            ## Seconds before coming back (0 = stay down).
@export var nameplate_height: float = 212.0      ## How high above the feet the name tag sits.

@export_group("Wandering")
@export var wander_running: bool = false       ## Run instead of walk while wandering.
@export var walk_speed: float = 90.0
@export var wander_run_speed: float = 220.0
@export var wander_radius: float = 450.0       ## How far from the starting spot they roam.
@export var pause_time_min: float = 1.0        ## Seconds to stand still between walks.
@export var pause_time_max: float = 3.5

@export_group("Hunting")
@export var sight_range: float = 650.0         ## How far they can see.
@export var sight_angle: float = 120.0         ## How wide their view is, in degrees.
@export var hearing_range: float = 140.0       ## They notice you this close even from behind.
@export var gunshot_hearing: float = 700.0     ## Gunshots this close make them come and look.
@export var reaction_time: float = 0.45        ## Pause after spotting you (the "!") before they move.
@export var chase_speed: float = 260.0         ## Running after you. (Base sprint is 288.)
@export var aim_range: float = 340.0           ## Closer than this they pull the pistol.
@export var aim_walk_speed: float = 85.0
@export var keep_distance: float = 230.0       ## They stop and aim from about this far.
@export var search_time: float = 4.0           ## Seconds spent looking around after losing you.

@export_group("Shooting")
@export var shoot_damage: float = 10.0         ## Damage per hit on the player.
@export var draw_time: float = 0.5             ## Seconds after pulling the pistol before the first shot.
@export var fire_interval_min: float = 0.8     ## Seconds between shots (random between min and max).
@export var fire_interval_max: float = 1.4
@export var burst_size: int = 1                ## Shots per trigger pull (an Uzi fires bursts).
@export var burst_gap: float = 0.1             ## Seconds between the shots of one burst.
@export var aim_anim := "aim_pistol"           ## Animation for standing and aiming (aim_<gun>).
@export var aim_walk_anim := "aim_pistol_walk" ## Walking while aiming. Empty: he runs in without shooting, then stands and fires.
@export var muzzle_px: Dictionary = {}         ## Where the gun barrel is in each aim pose (pixels in the art). Empty = the pistol table.
@export var inaccuracy: float = 6.0            ## How far off a shot can go, in degrees either side.
@export var moving_target_miss: float = 10.0   ## Extra inaccuracy when you move fast (sprinting/dashing), in degrees.
@export var bullet_speed: float = 1260.0       ## Slower than yours, so you can see them coming (and dodge).
@export var bullet_range: float = 1000.0
@export var bullet_color: Color = Color(1.0, 0.45, 0.2)

@export_group("Animation")
@export var use_artist_colors := false         ## Keep the original palette on neon art.
## The speeds the animations were made for: moving faster or slower speeds the steps up or
## down so the feet don't slide.
@export var walk_anim_match_speed: float = 90.0
@export var run_anim_match_speed: float = 250.0
@export var aim_walk_anim_match_speed: float = 85.0

@export_group("Light Buffs")
## What standing in a coloured light does for them (see scripts/light_effects.gd).
@export var light_empower: float = 1.75        ## Pink: their NEXT light buff is this many times stronger.
@export var light_damage_boost: float = 0.5    ## Red: their shots do this much more damage (0.5 = +50%)...
@export var light_damage_time: float = 8.0     ## ...for this many seconds.
@export var light_speed_boost: float = 0.35    ## Orange: they move this much faster (0.35 = +35%)...
@export var light_speed_time: float = 8.0      ## ...for this many seconds.
@export var light_shield: float = 30.0         ## Blue: a shield that soaks this much damage.
@export var ability_shots: int = 4             ## Purple ability (Rush): they sense where you are, charge, and fire this many quick shots.
@export var ability_rush_time: float = 1.5     ## Seconds they charge at double speed.
@export_range(0.0, 0.5) var light_armor := 0.20
@export var light_armor_time := 8.0
var _armor_bonus := 0.0

@export_group("Getting Hit")
@export var hit_blink_time: float = 0.12       ## How long they blink red when shot.
@export var hit_blink_strength: float = 0.8    ## 0 = no red, 1 = solid red.
@export var hit_shake_time: float = 0.2        ## How long they shake when shot.
@export var hit_shake_strength: float = 6.0    ## How far they shake, in pixels.
@export var armor: float = 0.0                 ## Cuts the damage they take (0.2 = 20% less).

@export_group("Run")
@export var is_elite: bool = false             ## Elites (Light Addict, Overseer) count for Harvest.
@export var drop_chance: float = 0.08          ## Chance to drop a health pack when eliminated.
@export var bullet_bleed: float = 0.0          ## Their bullets make you bleed (damage per second for a few seconds).
@export var bullet_knockback: float = 0.0      ## Their bullets push you back this hard.
@export_group("")

const Explosion = preload("res://scripts/effects/explosion.gd")
var stagger_timer := 0.0         # knocked off balance: can't act
var frozen_time := 0.0           # Freeze Frame also stops bursts and teleport sequences.
var _knock := Vector2.ZERO       # being pushed back
var weak_timer := 0.0            # Takes more damage while weakened.
var mark_timer := 0.0            # Parasite: hitting him heals you while > 0
var _death_info := {}
var impact_id := ""
var impact_material := ""
var impact_style := "bullet"
var impact_direction := Vector2.RIGHT
var impact_tier := 0
var impact_critical := false
var impact_power := 0.
var next_fx := 0
var hit_numbers := {}
var death_shift := Vector2.ZERO
var _standing := Transform2D.IDENTITY
var _smoke := 0.
var _launched := false
var _launch_credit := false
var _credit_frame := -10
var _last_impact := -36
var _last_shove := -36
var _plate_broken := false
var _impact_fx
# Neural Augments used on him
var confuse_timer := 0.0         # False Reality / Neural Hijack: fights other enemies instead of you
var _hijacked := false
var infect_timer := 0.0          # Contagion: a parasite eating at him
var infect_dps := 0.0
var _infect_tick := 0.0
var deathmark_timer := 0.0       # Deathmark: takes 35% more damage, explodes if he dies marked
var armor_break_timer := 0.0     # Rupture: his armor does nothing for a while
# Equipment used on him
var root_timer := 0.0            # Tether Mine: can't move (can still shoot)
var stasis_timer := 0.0          # Stasis Projector: everything he does is slowed right down
var scramble_timer := 0.0        # Signal Scrambler: shoots wildly, doesn't answer gunshots
var emp_timer := 0.0             # EMP Grenade: light buffs don't work on him
var _set_slow := 1.

## Paints the sprite toward a solid color (used for the red blink when hit).
const HIT_SHADER := """
shader_type canvas_item;
uniform vec4 flash_color : source_color = vec4(1.0, 0.08, 0.15, 1.0);
uniform float flash_amount = 0.0;
uniform bool artist_colors = false;
// Guard mesh joints are relative to the soles. Plant both feet while
// the knees compress, shoulders turn and the outside hand drops into aim.
uniform vec3 transfer = vec3(0.0);
void vertex() {
	if (transfer.z > 0.0) {
		float h = max(0.0, -VERTEX.y);
		float torso = smoothstep(35.0, 240.0, h);
		float arm = smoothstep(68.0, 170.0, abs(VERTEX.x)) * smoothstep(110.0, 245.0, h);
		VERTEX.x += transfer.x * torso * h * 0.052;
		VERTEX.y += transfer.z * torso * 13.0 + transfer.y * arm * 23.0;
	}
}
void fragment() {
	// COLOR includes the texture. Older sprites were shaded with a second sample.
	vec4 c = artist_colors ? COLOR : texture(TEXTURE, UV) * COLOR;
	c.rgb = mix(c.rgb, flash_color.rgb, flash_amount);
	COLOR = c;
}
"""

const DIRECTIONS := ["e", "se", "s", "sw", "w", "nw", "n", "ne"]
enum State { WANDER, ALERT, CHASE, SEARCH, DOWN }

var state := State.WANDER
var home := Vector2.ZERO
var patrol: RefCounted
var patrol_surface: Node
var target := Vector2.ZERO
var walking := false
var pause_timer := 0.0
var stuck_timer := 0.0
var state_timer := 0.0
var look_timer := 0.0
var last_seen := Vector2.ZERO
var lost_timer := 0.0
var anim_action := "idle"        # idle, walk, run, aim_pistol, aim_pistol_walk
var facing := "s"
var blink_timer := 0.0
var shake_timer := 0.0
var health := 0.0
var dead := false
var nameplate: Node2D
var hit_material: ShaderMaterial
var agent: NavigationAgent2D
var _path_started := false
var _path_deck: Node
var player: Node2D
var fire_timer := 0.0
var _burst_n := 0                # shots fired so far in this burst
var recoil_offset := Vector2.ZERO  # pushes the sprite back for a moment after a heavy shot (sniper)
# light buffs (from standing in coloured lights; see scripts/light_effects.gd)
var buffs := {}                  # gun (damage up), speed, light (empowered) -> seconds left
var shield := 0.0
var empowered := false           # pink: the next light buff is stronger
var height := 0.0                # how far up they stand (on stairs or a landing), screen pixels
var on_piece: Node = null        # the stairs/landing they're on (null = the ground)
var last_seen_piece: Node = null # the stairs/landing the player was on when last seen
var _climbing: Node = null        # stairs they've reached the bottom of and are walking up
var _damage_boost := 0.0
var _speed_boost := 0.0
var _burst_left := 0
var _burst_timer := 0.0
var _rush_timer := 0.0

@onready var sprite: AnimatedSprite2D = $Sprite


var terrain_kind := ""
var mutation_haste := 1.
var spectral_phase := false
var steam_hidden := false
var steam_revealed := false


func terrain_attack() -> void:
	if terrain_kind=="steam":
		steam_revealed = true
		steam_hidden = false
		modulate.a = 1.


func _ready() -> void:
	add_to_group("npc")
	if Run.archives.live: Run.archives.live.encounter(self)
	impact_id = ImpactRules.identity(self)
	impact_material = ImpactRules.material(impact_id)
	# Only enlarge damage sensors. FeetCollision still fits the same paths.
	for sensor in [$Hitbox/Shape, $FeetHitbox/Shape]:
		var shape: Shape2D = sensor.shape.duplicate()
		if shape is RectangleShape2D:
			shape.size *= Vector2(1.65, 1.30)
		elif shape is CircleShape2D:
			shape.radius *= 1.55
		sensor.shape = shape
	home = global_position
	pause_timer = randf_range(0.3, 1.5)
	facing = DIRECTIONS.pick_random()
	health = max_health
	nameplate = Nameplate.new()
	nameplate.name_text = display_name
	nameplate.max_health = max_health
	nameplate.health = health
	nameplate.position = Vector2(0, -nameplate_height)
	add_child(nameplate)
	var shader := Shader.new()
	shader.code = HIT_SHADER
	hit_material = ShaderMaterial.new()
	hit_material.shader = shader
	hit_material.set_shader_parameter("flash_amount",0.)
	hit_material.set_shader_parameter("artist_colors", use_artist_colors)
	sprite.material = hit_material
	agent = NavigationAgent2D.new()
	agent.path_desired_distance = 24.0
	agent.target_desired_distance = 14.0
	agent.radius = 30.0
	add_child(agent)
	var aura := preload("res://scripts/effects/buff_aura.gd").new()
	aura.player = self
	add_child(aura)
	_update_height()


var _render_tick := -1

func _process(_delta: float) -> void:
	# A high refresh display can present multiple frames per enemy tick.
	var tick := Engine.get_physics_frames()
	if tick==_render_tick and frozen_time<=0 and sprite.has_method("_draw_pose"):
		sprite.queue_redraw()
	_render_tick = tick


func _physics_process(delta: float) -> void:
	# Freeze Frame pauses actions in real seconds. Other augment effects
	# (including damage over time) keep ticking on the enemy clock.
	var elapsed := delta
	delta *= mutation_haste
	_set_slow = 1.
	if not dead and (has_meta("set_time") or has_meta("set_slow")):
		var rider = get_tree().get_first_node_in_group("player")
		if rider and rider.get("sets"):
			if get_meta("set_time",0.)>rider.sets.time and rider.sets.full(19): _set_slow = .3
			elif get_meta("set_slow",0.)>rider.sets.time and rider.sets.full(18): _set_slow = .5
			else:
				remove_meta("set_time")
				remove_meta("set_slow")
	delta *= _set_slow
	delta *= Run.enemy_time           # Time Fracture slows enemies down
	root_timer = maxf(root_timer - delta, 0.0)
	stasis_timer = maxf(stasis_timer - delta, 0.0)
	scramble_timer = maxf(scramble_timer - delta, 0.0)
	emp_timer = maxf(emp_timer - delta, 0.0)
	if stasis_timer > 0.0:
		delta *= 0.25                  # Stasis Projector
	_update_augment_marks(delta)
	if frozen_time > 0.0:
		frozen_time = maxf(0.0, frozen_time - elapsed)
		if frozen_time > 0.0 and not dead:
			sprite.pause()
			return
		_resume_frames()
	if player == null or not is_instance_valid(player):
		player = get_tree().get_first_node_in_group("player")
	state_timer += delta
	weak_timer = maxf(weak_timer - delta, 0.0)
	mark_timer = maxf(mark_timer - delta, 0.0)
	if stagger_timer > 0.0 and not dead:
		# Knocked off balance and pushed back for a moment.
		stagger_timer -= delta
		velocity = _knock
		var drag := 310. if terrain_kind=="ice" else 520. if terrain_kind=="slime" else 900.
		_knock = _knock.move_toward(Vector2.ZERO,drag*delta)
		var incoming := velocity
		_keep_off_ledges(delta)
		move_and_slide()
		_update_height()
		if _launched: _impact_collision(incoming)
		_update_light_buffs(delta)
		_update_animation(delta)
		return
	if not dead and player and (Run.chip_set(1) or Run.chip_set(5)) and player.get("sets"):
		var effects = player.sets
		if effects.full(1) and get_meta("blind_until",0.)>effects.time:
			velocity = Vector2.ZERO
			nameplate.status = "BLINDED"
			_update_animation(delta)
			return
		var lure: Dictionary = effects.decoy
		if lure and not effects.boss(self) and effects.near(self,lure.pos,lure.h,lure.r):
			nameplate.status = "DECOY"
			if global_position.distance_to(lure.pos)>90.: _move_to(lure.pos,chase_speed,delta)
			else: velocity = Vector2.ZERO
			_update_animation(delta)
			return
	match state:
		State.WANDER: _wander(delta)
		State.ALERT: _alert(delta)
		State.CHASE: _chase(delta * (1.3 if buffs.has("adrenaline") else 1.0))
		State.SEARCH: _search(delta)
		State.DOWN: velocity = Vector2.ZERO
	_update_light_buffs(delta)
	_update_animation(delta)


# ---------------------------------------------------------------- states

func _wander(delta: float) -> void:
	nameplate.status = ""
	if _can_see_player(false):
		_spot_player()
		return
	if walking:
		var speed := wander_run_speed if wander_running else walk_speed
		if patrol:
			speed = maxf(speed, minf(walk_speed * 1.55, chase_speed))
			if patrol.searching:
				speed = maxf(speed, chase_speed)
		if _move_to(target, speed, delta, patrol_surface) or (patrol and patrol.blocked(global_position,delta)):
			_stop()
		anim_action = "run" if wander_running or (patrol and patrol.searching) else "walk"
	else:
		velocity = Vector2.ZERO
		anim_action = "idle"
		pause_timer -= delta
		if pause_timer <= 0.0 and (not patrol or patrol.due(4)):
			_pick_new_spot()


func _alert(_delta: float) -> void:
	# Just spotted the player: freeze for a moment, facing them, with a "!" overhead.
	velocity = Vector2.ZERO
	anim_action = "idle"
	nameplate.status = "!"
	if player:
		_face(player.global_position - global_position)
	if state_timer >= reaction_time:
		_set_state(State.CHASE)


func _chase(delta: float) -> void:
	nameplate.status = "!"
	if _can_see_player(true):
		_see_player_at()
		lost_timer = 0.0
		var to_player := player.global_position - global_position
		var dist := to_player.length()
		if dist > aim_range:
			# Far away: run after them (around props).
			_move_to(last_seen, chase_speed, delta, last_seen_piece)
			anim_action = "run"
		else:
			if not anim_action.begins_with("aim"):
				fire_timer = draw_time   # just pulled the pistol
			# Finish descending a curb even when the rider is directly below.
			var elevated: bool = on_piece != last_seen_piece or absf(height - float(player.get("height"))) > 40.0
			if (dist > keep_distance or elevated) and not _can_aim_walk():
				# no walking-while-aiming pose: run in, gun down, then stand and fire
				_move_to(last_seen, chase_speed, delta, last_seen_piece)
				anim_action = "run"
				_burst_n = 0
				return
			if dist > keep_distance or elevated:
				# Close: pistol out, closing in while aiming.
				_move_to(last_seen, aim_walk_speed, delta, last_seen_piece)
				anim_action = aim_walk_anim
			else:
				# Close enough: stand and aim.
				velocity = Vector2.ZERO
				anim_action = aim_anim
			_face(to_player)
			fire_timer -= delta
			if fire_timer <= 0.0:
				_shoot()
				_burst_n += 1
				if _burst_n < burst_size:
					fire_timer = burst_gap            # the rest of the burst
				else:
					_burst_n = 0
					fire_timer = randf_range(fire_interval_min, fire_interval_max)
	else:
		# Lost sight: head to where they were last seen.
		lost_timer += delta
		var arrived := _move_to(last_seen, chase_speed, delta, last_seen_piece)
		anim_action = "run"
		if arrived or (lost_timer > 0.6 and stuck_timer > 0.4):
			_set_state(State.SEARCH)


func _search(delta: float) -> void:
	# Stand where the player was last seen and look around.
	nameplate.status = "?"
	velocity = Vector2.ZERO
	anim_action = "idle"
	if _can_see_player(false):
		_spot_player()
		return
	look_timer -= delta
	if look_timer <= 0.0:
		look_timer = randf_range(0.6, 1.1)
		var i := DIRECTIONS.find(facing)
		facing = DIRECTIONS[wrapi(i + [-2, -1, 1, 2, 3].pick_random(), 0, 8)]
	if state_timer >= search_time:
		_set_state(State.WANDER)
		_stop()


func _set_state(s: State) -> void:
	state = s
	state_timer = 0.0
	stuck_timer = 0.0


func _spot_player() -> void:
	_see_player_at()
	_set_state(State.ALERT)


## Called by the player's gun: go and look where the shot came from.
func heard_gunshot(from: Vector2) -> void:
	if scramble_timer > 0.0:
		return                         # Signal Scrambler: not listening
	if dead or state == State.CHASE or state == State.ALERT:
		return
	if global_position.distance_to(from) <= gunshot_hearing:
		last_seen = from
		last_seen_piece = player.get("on_piece") if player and from.distance_to(player.global_position) < 8.0 else null
		_set_state(State.CHASE)   # runs to the spot; if they don't see anyone there they search


func _muzzle_offset() -> Vector2:
	# Aiming may turn the guard before the animation catches up with him.
	var pose := aim_anim + "_" + facing
	if sprite.animation == "hurt_aim_" + facing:
		pose = sprite.animation
	var frames := sprite.sprite_frames
	if frames and frames.has_animation(pose):
		var tex := frames.get_frame_texture(pose, sprite.frame if sprite.animation == pose else 0)
		if tex and tex.has_meta("effect_origin"):
			return tex.get_meta("effect_origin") * sprite.scale
	var art: Vector2 = muzzle_px.get(facing, MUZZLE[facing])
	return (art - ART_FEET) * sprite.scale


func _new_bullet() -> Bullet:
	return Bullet.take(Bullet) as Bullet


func _shot_directions(dir: Vector2) -> Array[Vector2]:
	return [dir]


# Most ranged enemies share this release, even for multi-pellet volleys.
func _shot_sound() -> String:
	var actor: String = get_script().resource_path.get_file().get_basename()
	if actor == "npc_wander":
		return "h2" if burst_size > 1 else "h1"
	return actor


func _shoot() -> void:
	terrain_attack()
	# The facing can change earlier in this tick, before _update_animation runs.
	var pose := anim_action + "_" + facing
	var frames := sprite.sprite_frames
	var index := sprite.frame if pose == sprite.animation else 0
	var art := frames.get_frame_texture(pose, index) if frames and frames.has_animation(pose) else null
	var muzzle_art: Vector2 = muzzle_px.get(facing, MUZZLE[facing])
	var muzzle := (muzzle_art - ART_FEET) * sprite.scale if frames else _muzzle_offset()
	if art and art.has_meta("effect_origin"):
		muzzle = art.get_meta("effect_origin") * sprite.scale
		recoil_offset = Vector2(-signf(muzzle.x) * 3.0, -1.5)
		create_tween().tween_property(self, "recoil_offset", Vector2.ZERO, 0.12)
	var from := global_position + muzzle + Vector2(0, -height)
	# Bullets fly at gun height and hit what's on their path along the floor (see bullet.gd), so
	# aim so that path runs through his feet. If one of them is up on stairs or a landing, the
	# bullet climbs or drops on the way so it reaches his chest.
	var gun_height := -muzzle.y
	var start_height := gun_height + height
	var player_height: float = player.get("height") if player.get("height") != null else 0.0
	var target_height := gun_height + player_height
	var start_floor := global_position + Vector2(muzzle.x, 0)
	var to_player := player.global_position - start_floor
	# Harder to hit you while you move: the faster, the more they miss.
	var speed_now: float = (player as CharacterBody2D).velocity.length() if player is CharacterBody2D else 0.0
	var spread := inaccuracy + moving_target_miss * clampf(speed_now / 320.0, 0.0, 1.0) + (20.0 if scramble_timer > 0.0 else 0.0)
	var dir := to_player.normalized().rotated(deg_to_rad(randf_range(-spread, spread)))
	# No friendly fire: their bullets pass through other henchmen.
	var skip: Array[RID] = [get_rid()]
	for h in get_tree().get_nodes_in_group("npc"):
		if has_meta("gang") and h.has_meta("gang") and h.get_meta("gang")!=get_meta("gang"):
			continue
		if confuse_timer > 0.0 and h != self:
			continue               # confused / hijacked: his shots can hit other enemies
		skip.append(h.get_rid())
		skip.append(h.get_node("Hitbox").get_rid())
		skip.append(h.get_node("FeetHitbox").get_rid())
	EnemyAudio.play(self,_shot_sound(),EnemyAudio.Lane.ATTACK,.04)
	for direction in _shot_directions(dir):
		var bullet := _new_bullet()
		bullet.direction = direction
		bullet.speed = bullet_speed
		bullet.max_distance = bullet_range
		bullet.damage = shoot_damage * (1.0 + _damage_boost if buffs.has("gun") else 1.0) * Run.enemy_damage_mult()
		bullet.info = {"kind": "bullet", "attacker": self, "bleed": bullet_bleed, "knockback": bullet_knockback}
		if confuse_timer > 0.:
			bullet.info.controlled_by = "neural_hijack" if _hijacked else "false_reality"
		bullet.color = bullet_color
		bullet.height = start_height
		bullet.height_rate = (target_height - start_height) / maxf(to_player.length(), 60.0)
		bullet.exclude = skip
		get_parent().add_child(bullet)
		bullet.global_position = from
	var flash := MuzzleFlash.new()
	flash.size = 0.8
	flash.color = bullet_color
	flash.position = muzzle + Vector2(0, -height)
	flash.rotation = dir.angle()
	flash.z_index = -1 if facing == "n" else 1
	add_child(flash)
	# Their shots are loud too: other henchmen nearby come over.
	for h in get_tree().get_nodes_in_group("npc"):
		if h != self:
			h.heard_gunshot(player.global_position)


# ---------------------------------------------------------------- senses

## A hologram can attract attacks without having a physics body to exclude.
func _target_exclusions() -> Array[RID]:
	var skip: Array[RID] = [get_rid()]
	if is_instance_valid(player) and player is CollisionObject2D:
		skip.append(player.get_rid())
	return skip


func _sees_invisible() -> bool:
	return false


## True if the player is in view. 'tracking' = already hunting them: no need to be facing them,
## and they can follow a little further than they first notice.
func _can_see_player(tracking: bool) -> bool:
	if player == null or dead or player.get("dead") == true or player.get("steam_hidden")==true or (player.get("invisible") == true and not _sees_invisible()):
		return false
	var to := player.global_position - global_position
	var dist := to.length()
	# (confused or hijacked, his target can be another henchman, whose state isn't a word)
	var sneaking: bool = player.is_in_group("player") and player.get("state") == "crouch"
	var see := sight_range * (1.3 if tracking else 1.0) * (0.6 if sneaking and not tracking else 1.0)
	if dist > see:
		return false
	var hear := 0.0 if sneaking else hearing_range
	if not tracking and dist > hear:
		var facing_vec := Vector2.RIGHT.rotated(DIRECTIONS.find(facing) * PI / 4.0)
		if absf(rad_to_deg(facing_vec.angle_to(to))) > sight_angle / 2.0:
			return false
	# Line of sight: a prop in between hides the player.
	var query := PhysicsRayQueryParameters2D.create(global_position, player.global_position, 1, [get_rid()])
	var hit := get_world_2d().direct_space_state.intersect_ray(query)
	return hit.is_empty() or hit.collider == player or (hit.collider as Node).is_in_group("npc")


# ---------------------------------------------------------------- moving

## Moves toward a point (finding a way around props). Returns true once there.
## 'piece' = the stairs/landing that point is up on (null = the ground): to get there they walk
## to the bottom of those stairs and up; to come down they walk back down the stairs first.
func _move_to(point: Vector2, speed: float, delta: float, piece: Node = null) -> bool:
	if piece != null and not is_instance_valid(piece):
		piece = null
	if on_piece == piece and global_position.distance_to(point) < 14.0:
		velocity = Vector2.ZERO
		return true
	var goal := point
	var straight := false          # up on stairs there's no pathfinding: walk straight
	var waypoint: Array = patrol.steering(self,point) if patrol else []
	if waypoint:
		goal = waypoint[0]
		straight = waypoint[1]
		# Close long inter-block gaps quickly. Return to normal movement
		# before reaching combat range, including for slower enemies.
		if patrol.searching and speed>=chase_speed:
			speed = lerpf(speed,maxf(speed,480.),smoothstep(850.,1800.,patrol.travel_distance(global_position)))
	elif on_piece != piece and on_piece != null and on_piece.modular:
		var route: Array = on_piece.route_to(piece) if piece != null and piece.modular else []
		if route.is_empty():
			route = on_piece.route_to_ground()
		straight = true
		if route.size() > 1:
			var edge: Vector2 = on_piece.connections[route[1]]
			goal = edge.move_toward(route[1].global_position, 24.0)
			# A perimeter stair can descend away from the district center.
			# Walk through its low edge before turning onto the street.
			if route[1].district and route[1].get_parent()==on_piece.get_parent():
				goal = on_piece.entry_point()
			elif on_piece.district and patrol:
				# The navigation mesh excludes ramps. Approach the centre of
				# the low edge from the flat side before stepping onto it.
				var approach: Vector2 = edge.move_toward(on_piece.global_position,78.)
				if route[1].get_parent() == on_piece.get_parent():
					approach = route[1].entry_point()
				if global_position.distance_to(edge) > 85. and global_position.distance_to(approach) > 25.:
					goal = approach
					straight = false
					# At a newly crossed seam the nearest nav polygon can still
					# be across the gap. Step inside before querying the agent.
					for incoming in on_piece.connections:
						if incoming.get_parent()==on_piece.get_parent(): continue
						var seam: Vector2 = on_piece.connections[incoming]
						if global_position.distance_to(seam)<55.:
							goal = seam.move_toward(on_piece.global_position,78.)
							straight = true
							break
			elif on_piece.district and global_position.distance_to(edge) > 120.:
				straight = false
		else:
			goal = on_piece.entry_point()
	elif on_piece != piece:
		if on_piece != null:
			# get off this piece: back to the top of the stairs, then down them
			straight = true
			goal = on_piece.high_global() if on_piece.on_landing(global_position) else on_piece.entry_point()
		else:
			# walk to the bottom of the stairs, then (once there) up them
			if piece.modular:
				var route: Array = piece.route_to_ground()
				if route.is_empty():
					velocity = Vector2.ZERO
					return false
				piece = route.back()
			var at_entry := global_position.distance_to(piece.entry_point())
			if _climbing != piece and at_entry <= 26.0:
				_climbing = piece
			elif _climbing == piece and at_entry > 160.0:
				_climbing = null                # wandered off: walk back to the bottom
			if _climbing == piece:
				straight = true
				goal = piece.high_global()
			else:
				goal = piece.entry_point()
	elif on_piece != null:
		straight = not on_piece.district
		if not on_piece.on_landing(global_position) and on_piece.on_landing(point):
			goal = on_piece.high_global()       # up the stairs first, then across the landing
	var dir := goal - global_position
	if not straight and not (state == State.WANDER and patrol and patrol.stepping_clear):
		if agent.target_position != goal and (not patrol or not _path_started or _path_deck != on_piece or patrol.retarget(agent.target_position,goal,global_position)):
			agent.target_position = goal
			_path_started = true
			_path_deck = on_piece
		var next := agent.get_next_path_position()
		dir = next - global_position
		if dir.length() < 1.0:
			dir = goal - global_position
	speed *= Pace.MOVEMENT
	if waypoint and speed>=chase_speed*Pace.MOVEMENT and terrain_kind in ["belt","gravity","flux"]:
		speed += patrol.against_current(self,dir.normalized())
	var desired := dir.normalized() * speed * _speed_mult()
	if terrain_kind=="slime":
		desired *= .54
	velocity = velocity.move_toward(desired,780.*delta) if terrain_kind=="ice" else desired
	_keep_off_ledges(delta)
	var before := global_position
	move_and_slide()
	_update_height()
	# Crowds funnel through the same narrow ramp mouths. Let a pair
	# squeeze past each other while travelling, keeping walls solid.
	if waypoint and global_position.distance_to(point)>850.:
		for index in get_slide_collision_count():
			var body = get_slide_collision(index).get_collider()
			if body is CharacterBody2D and body.get("patrol") and body.patrol.searching and not body in get_collision_exceptions():
				_pass_ally(body)
	# Bumped into something and not getting anywhere?
	if global_position.distance_to(before) < speed * delta * 0.25:
		stuck_timer += delta
		if state == State.WANDER and stuck_timer > 0.4:
			if patrol:
				patrol.detour = true
			velocity = Vector2.ZERO
			return true   # give up on this spot
	else:
		stuck_timer = 0.0
	_face(velocity)
	return false


func _pass_ally(body: CharacterBody2D):
	add_collision_exception_with(body)
	await get_tree().create_timer(.55,false,true).timeout
	if is_instance_valid(body):
		remove_collision_exception_with(body)


# Stairs rise gradually; a sudden jump in height is a ledge (the side of the stairs or a
# landing) - don't step off it (slide along instead), same rule as the player.
func _keep_off_ledges(delta: float) -> void:
	var step := velocity * delta
	if step.length() < 0.01 or _can_step(step):
		return
	if _can_step(Vector2(step.x, 0.0)):
		velocity.y = 0.0
	elif _can_step(Vector2(0.0, step.y)):
		velocity.x = 0.0
	else:
		velocity = Vector2.ZERO


func _can_step(step: Vector2) -> bool:
	var ahead := global_position + step + step.normalized() * 6.0
	var next := Walkable.level_height(get_tree(), ahead, on_piece)
	var h: float = next[0]
	if on_piece == null and next[1] != null and (next[1].district or next[1].district_lift > 0):
		return false
	if on_piece != null and on_piece.modular and next[1] == null:
		return on_piece.edge_height(on_piece.edge_near(ahead)) <= 8.0
	return absf(h - height) <= 12.0 + 8.0 * (step.length() + 6.0)


## Up on stairs or a landing (or back down on the ground).
func _update_height() -> void:
	var r := Walkable.level_height(get_tree(), global_position, on_piece)
	on_piece = r[1]
	z_index = 1 if on_piece != null else 0
	# up on a piece its edges keep them on it; walking up from the bottom on purpose, the wall
	# under the stairs/platform doesn't stop them either
	if on_piece != null:
		_climbing = null
	collision_mask = (1 if on_piece.district else 0) if on_piece != null else (1 if _climbing != null else 1 | Walkable.GROUND_BLOCK_LAYER)
	if not is_equal_approx(r[0], height):
		height = r[0]
		$Hitbox.position.y = -height
		nameplate.position.y = -nameplate_height - height
		queue_redraw()


## Where the player is now, and whether he's up on stairs/a landing.
func _see_player_at() -> void:
	last_seen = player.global_position
	last_seen_piece = player.get("on_piece")


func _pick_new_spot() -> void:
	if patrol:
		var destination: Array = patrol.next_stop(self)
		target = destination[0]
		patrol_surface = destination[1]
		walking = true
		stuck_timer = 0.0
		return
	var angle := randf() * TAU
	var dist := randf_range(wander_radius * 0.3, wander_radius)
	# Squash the circle vertically so it matches the isometric floor.
	target = home + Vector2(cos(angle), sin(angle) * 0.5) * dist
	walking = true
	stuck_timer = 0.0


func _stop() -> void:
	walking = false
	patrol_surface = null
	pause_timer = randf_range(pause_time_min, pause_time_max)
	if patrol:
		pause_timer *= 0.08 if patrol.searching else 0.35


func _face(dir: Vector2) -> void:
	if dir.length() < 1.0:
		return
	facing = DIRECTIONS[wrapi(roundi(dir.angle() / (PI / 4.0)), 0, 8)]


# ---------------------------------------------------------------- looks

var guard_action := ""
var guard_time := 0.


func _guard_transfer(action: String, delta: float) -> void:
	if guard_action!=action:
		if guard_action!="" and action!="down":
			guard_time = .12
		elif action=="down":
			guard_time = 0.
			hit_material.set_shader_parameter("transfer",Vector3.ZERO)
		guard_action = action
	if guard_time<=0.: return
	guard_time = maxf(0.,guard_time-delta)
	var bend := sin(PI*guard_time/.12)
	var heading := Vector2.RIGHT.rotated(DIRECTIONS.find(facing)*PI/4.).x
	var aiming := action in [aim_anim,aim_walk_anim]
	var lean := 1. if action=="run" else -.65
	hit_material.set_shader_parameter("transfer",Vector3(heading*lean*bend,bend if aiming else 0.,bend))


func _update_animation(delta: float) -> void:
	var action := anim_action
	if velocity.length() < 1.0 and action in ["walk", "run", aim_walk_anim]:
		action = aim_anim if action == aim_walk_anim else "idle"
	if dead and sprite.sprite_frames.has_animation("down_" + facing):
		action = "down"
	elif action != "roll" and shake_timer > 0.0 and recoil_offset.is_zero_approx() and sprite.sprite_frames.has_animation("hurt_" + facing):
		action = "hurt_aim" if action in [aim_anim, aim_walk_anim] and sprite.sprite_frames.has_animation("hurt_aim_" + facing) else "hurt"
	_guard_transfer(action,delta)
	var anim := action + "_" + facing
	if not sprite.sprite_frames.has_animation(anim):
		anim = "idle_" + facing
	if sprite.animation != anim:
		var previous := String(sprite.animation).rsplit("_",true,1)[0]
		var steps := ["walk","run",aim_walk_anim]
		var keep_phase := previous==action or (previous in steps and action in steps)
		var phase := 0.
		if keep_phase and sprite.sprite_frames.has_animation(sprite.animation):
			phase = (sprite.frame+sprite.frame_progress)/maxi(1,sprite.sprite_frames.get_frame_count(sprite.animation))
		sprite.play(anim)
		if keep_phase:
			var sample := phase*sprite.sprite_frames.get_frame_count(anim)
			sprite.set_frame_and_progress(floori(sample),fmod(sample,1.))
	var match_speed := walk_anim_match_speed
	if action == "run":
		match_speed = run_anim_match_speed
	elif action == aim_walk_anim and _can_aim_walk():
		match_speed = aim_walk_anim_match_speed
	if action == "down":
		sprite.speed_scale = 1.0 # The existing fade runs in real time.
	elif action in ["hurt", "hurt_aim"]:
		sprite.speed_scale = Run.enemy_time
	else:
		sprite.speed_scale = (clampf(velocity.length() / match_speed, 0.5, 2.0) if velocity.length() > 1.0 else 1.0) * Run.enemy_time

	_update_hit_feedback(delta)


func _update_hit_feedback(delta: float) -> void:
	if "pose_blend" in sprite and not sprite.has_method("play_action"):
		var pose_id := anim_action
		if "action" in self and self.get("action")!="":
			pose_id = str(self.get("action"))
		elif "_move" in self and self.get("_move")!="":
			pose_id = str(self.get("_move"))
		elif "swing" in self and self.get("swing")>0.:
			pose_id = "swing"
		sprite.pose_blend.transition("down" if dead else pose_id,delta)
	if blink_timer>0.:
		blink_timer = maxf(blink_timer-delta,0.)
		var intensity := blink_timer/maxf(.001,hit_blink_time)
		hit_material.set_shader_parameter("flash_amount",hit_blink_strength*intensity*Settings.hit_flash*.01)
	sprite.position = Vector2(0,-height)+recoil_offset+death_shift
	if shake_timer>0.:
		shake_timer = maxf(shake_timer-delta,0.)
		var fade := shake_timer/maxf(.001,hit_shake_time)
		var jolt := fade*fade*(1.25+.45*sin(fade*11.))
		sprite.position += impact_direction*hit_shake_strength*impact_power*jolt
	if not dead and health<max_health*.24 and is_instance_valid(_impact_fx):
		_smoke -= delta
		if _smoke<=0.:
			_smoke = .52+.03*(get_instance_id()%7)
			_impact_fx.worn(self)


func flash_tint(tint: Color,dir: Vector2,power: float):
	impact_power = power
	impact_direction = dir
	hit_material.set_shader_parameter("flash_color",tint)
	blink_timer = hit_blink_time
	shake_timer = hit_shake_time


# ---------------------------------------------------------------- light buffs

const LIGHT_COLORS := {
	"pink": Color(1.0, 0.35, 0.75), "red": Color(1.0, 0.25, 0.25), "orange": Color(1.0, 0.6, 0.2),
	"blue": Color(0.4, 0.75, 1.0), "purple": Color(0.8, 0.4, 1.0), "green": Color(0.4, 1.0, 0.45),
}


## Called on entry and repeated exposure to a light.
func light_hit(colour: String, light: Node) -> Variant:
	if dead or frozen_time > 0:
		return null
	if emp_timer > 0.0:
		return null                    # EMP: his light buffs are fried
	if light != null and light.has_method("is_friendly") and light.is_friendly():
		return null                    # the player took this light over (Chromatic Override)
	if colour == "pink":
		empowered = true
		buffs["light"] = 9999.0          # shown as a pink ring until used
		_say("EMPOWERED", colour)
		return null
	var m := light_empower if empowered else 1.0
	empowered = false
	buffs.erase("light")
	match colour:
		"red":
			_damage_boost = light_damage_boost * m
			buffs["gun"] = light_damage_time
			_say("DAMAGE UP", colour)
		"orange":
			_speed_boost = light_speed_boost * m
			buffs["speed"] = light_speed_time
			_say("SPEED UP", colour)
		"blue":
			shield = light_shield * m
			_say("SHIELD %d" % int(shield), colour)
		"purple":
			_use_ability(m)
		"green":
			if not buffs.has("light_armor"):
				_say("ARMOR UP", colour)
			# Refresh without stacking or weakening a pink-empowered pulse.
			_armor_bonus = maxf(_armor_bonus, minf(light_armor * m, 0.9))
			buffs["light_armor"] = light_armor_time
	return null


## Purple: Rush. They sense where you are, charge at you, and fire a quick burst when they can see you.
func _use_ability(m: float) -> void:
	_say("RUSH!", "purple")
	if player == null or player.get("dead") == true:
		return
	_see_player_at()
	_set_state(State.CHASE)
	var rush := _shot_sound()+"_rush"
	if EnemyAudio.BANK.clips.has(rush):
		EnemyAudio.play(self,rush)
	_rush_timer = ability_rush_time
	_burst_left = int(round(ability_shots * m))
	_burst_timer = 0.25


func _armor_multiplier() -> float:
	if armor_break_timer > 0.0:
		return 1.0
	return (1.0 - armor) * (1.0 - _armor_bonus if buffs.has("light_armor") else 1.0)


func clear_light_buffs() -> void:
	_armor_bonus = 0.0
	buffs.clear()
	shield = 0.0
	empowered = false


func _flash(at: Vector2) -> void:
	var f := GreenFlash.new()
	get_parent().add_child(f)
	f.global_position = at


func _say(text: String, colour: String) -> void:
	FloatText.show_at(get_parent(), global_position + Vector2(0, -height - nameplate_height - 30), text, LIGHT_COLORS.get(colour, Color.WHITE), 18)


func _speed_mult() -> float:
	var s := 1.0
	if buffs.has("encore"):
		s += .35
	if buffs.has("speed"):
		s += _speed_boost
	if _rush_timer > 0.0:
		s *= 2.0
	if root_timer > 0.0:
		return 0.0                     # Tether Mine
	return s * _set_slow * Run.enemy_time * (0.25 if stasis_timer > 0.0 else 1.0) * (1.3 if buffs.has("adrenaline") else 1.0)


func _update_light_buffs(delta: float) -> void:
	for kind in buffs.keys():
		buffs[kind] -= delta
		if buffs[kind] <= 0.0:
			buffs.erase(kind)
			if kind == "light_armor":
				_armor_bonus = 0.0
	_rush_timer = maxf(_rush_timer - delta, 0.0)
	# Rush burst: quick shots whenever they can see you
	if _burst_left > 0 and not dead:
		_burst_timer -= delta
		if _burst_timer <= 0.0 and _can_see_player(true):
			_face(player.global_position - global_position)
			anim_action = aim_anim
			_shoot()
			_burst_left -= 1
			_burst_timer = 0.15


## A green pulse for summoned guards.
class GreenFlash extends Node2D:
	var _t := 0.0

	func _process(delta: float) -> void:
		_t += delta
		if _t > 0.5:
			queue_free()
		queue_redraw()

	func _draw() -> void:
		var k := _t / 0.5
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.45))
		draw_arc(Vector2.ZERO, 30.0 + 90.0 * k, 0.0, TAU, 40, Color(0.4, 1.0, 0.45, 1.0 - k), 6.0 * (1.0 - k) + 1.0)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		draw_rect(Rect2(-18 * (1.0 - k), -200, 36 * (1.0 - k), 200), Color(0.5, 1.0, 0.55, 0.5 * (1.0 - k)))


# ---------------------------------------------------------------- health

func _absorb_damage(damage: float, point: Vector2) -> float:
	# A blue light's shield soaks damage first.
	if shield > 0.0:
		var soaked := minf(shield, damage)
		shield -= soaked
		damage = maxf(damage - soaked, 0.0)
		if is_instance_valid(_impact_fx):
			_impact_fx.shield(self,point,impact_direction,soaked,shield<=0.)
		else:
			_plain_number(point,soaked,{},true)
	return damage


## Called by bullets (and blasts, abilities...) that hit this character.
## info identifies player hits, critical hits, abilities and damage type.
func hit(damage: float, point: Vector2, _direction: Vector2, info := {}) -> void:
	if dead or (spectral_phase and info.get("kind")=="bullet" and not info.get("environment",false)):
		return
	var from_player: bool = info.get("player", false)
	if buffs.has("bulwark") and armor_break_timer<=0.:
		damage *= .65
	if has_meta("plating") and armor_break_timer<=0.: damage *= .82
	var real_player := get_tree().get_first_node_in_group("player")
	if from_player:
		if Run.training.active: Run.training.contact(info)
		elif Run.archives.live: Run.archives.live.contact(info)
		_credit_frame = Engine.get_physics_frames()
		if "flood" in Run.mutation_perks and info.get("electric",false): damage *= 1.15
		if "burning" in Run.mutation_perks and (info.get("incendiary",false) or info.get("kind")=="explosive"): damage *= 1.2
		if real_player and real_player.get("debuffs") != null and real_player.debuffs.has("mutation"):
			damage *= .8
		if real_player and real_player.get("passives"):
			# Piercing and ricocheting shots must keep their roll for the next target.
			if info.has("weapon"):
				info = info.duplicate()
			damage = real_player.passives.resolve_hit(self, damage, info)
			if real_player.get("sets") and real_player.sets.enabled: damage = real_player.sets.outgoing(self,damage,info)
		damage *= _player_damage_mult()
	_impact_fx = real_player.get("impacts") if real_player else null
	impact_direction = _direction.normalized()
	var armored: bool = (armor_break_timer<=0. or info.get("crack",false)) and (armor>0. or buffs.has("light_armor") or buffs.has("bulwark") or has_meta("plating") or info.get("blocked",false))
	damage = _absorb_damage(damage, point)
	if damage <= 0.0:
		if player and state != State.CHASE:
			_see_player_at()
			_set_state(State.CHASE)
		return
	if deathmark_timer > 0.0:
		damage *= 1.35
	if info.get("rupture", false):
		armor_break_timer = 6.0
		weak_timer = maxf(weak_timer, 6.0)
	damage *= _armor_multiplier()
	if from_player and real_player and real_player.get("gold_fx") and not Run.gold.is_empty():
		real_player.gold_fx.dealt(self,damage,health)
	var hp_before := health
	health = maxf(health - damage, 0.0)
	var cracked: bool = armored and (info.get("crack",false) or info.get("rupture",false) or (not _plate_broken and health<=max_health*.35))
	if cracked and health>0.:
		_plate_broken = true
		armor_break_timer = maxf(armor_break_timer,2.25)
	if impact_material=="boss": Run.mastery.session.boss_damage(info)
	Run.record_damage(hp_before-health,info)
	if from_player and real_player and real_player.get("dead")!=true:
		if real_player.get("sets") and real_player.sets.enabled: real_player.sets.damage_dealt(self,hp_before-health,info)
		if "moon" in Run.mutation_perks: real_player.heal((hp_before-health)*.02)
		if health>0. and real_player.get("breach_ready") and not info.get("environment",false):
			real_player.breach_ready = false
			get_tree().call_group("mutation_city","repeat_hit",self,hp_before-health)
	nameplate.health = health
	if frozen_time <= 0 and String(sprite.animation).begins_with("hurt_"):
		sprite.play()
		sprite.frame = 0
	if is_instance_valid(_impact_fx):
		_impact_fx.hit(self,point,_direction,info,damage,hp_before,armored,cracked)
	else:
		_plain_number(point,damage,info)
		flash_tint(Color("ff3446"),impact_direction,1.)
	if health>0. and from_player and not info.has("knockback") and Engine.get_physics_frames()-_last_shove>=17:
		if info.get("clamp",false) or info.get("blast_fx",false):
			_last_shove = Engine.get_physics_frames()
			stagger(.23,impact_direction*(575. if info.get("clamp",false) else 495.))
	if from_player:
		_after_player_hit(damage, info, real_player)
	if health <= 0.0:
		_death_info = info
		_go_down()
	elif player and state != State.CHASE:
		# Shot: they know where you are now.
		_see_player_at()
		_set_state(State.CHASE)


# Chips that make the player's hits on him stronger.
func _player_damage_mult() -> float:
	var m := 1.0
	if weak_timer > 0.0:
		m *= 1.2
	return m


# What the player's chips do after a hit lands on him.
func _after_player_hit(damage: float, info: Dictionary, p: Node) -> void:
	if p == null:
		return
	if p.has_method("on_damage_dealt"):
		p.on_damage_dealt(damage)
	if info.get("kind", "") == "bullet" and p.has_method("on_weapon_hit"):
		p.on_weapon_hit(self, damage)
	if info.get("crit", false) and p.has_method("on_crit"):
		p.on_crit(self)
	if Run.has("parasite") and mark_timer > 0.0 and p.has_method("heal"):
		p.heal(damage * Run.power("parasite"))
	if info.get("ability", false) and Run.has("parasite"):
		mark_timer = 6.0


func _in_light() -> bool:
	for l in get_tree().get_nodes_in_group("light_fixture"):
		if l.is_lit() and l.covers(global_position, height):
			return true
	return false


func _plain_number(point: Vector2,amount: float,info: Dictionary,blue := false):
	var label := DamageNumber.take(DamageNumber) as DamageNumber
	label.amount = roundi(amount)
	label.critical = info.get("crit",false)
	if blue: label.color = Color("6ccaff")
	elif info.get("ability",false): label.color = Color("d899ff")
	get_parent().add_child(label)
	label.global_position = point-Vector2.DOWN*10.


# Only the first substantial, head-on collision during a launch counts. Use the
# existing swept body contacts, never a city-wide proximity query.
func _impact_collision(incoming: Vector2):
	if incoming.length_squared()<260.*260. or stagger_timer<=0.:
		_launched = false
		return
	for i in get_slide_collision_count():
		var contact := get_slide_collision(i)
		var speed := -incoming.dot(contact.get_normal())
		if speed<250.: continue
		var other := contact.get_collider()
		if not is_instance_valid(other) or other.is_in_group("player"): continue
		var enemy: bool = other.is_in_group("npc")
		if enemy and (other.get("dead")==true or absf(other.height-height)>42.): continue
		_launched = false
		_knock = Vector2.ZERO
		if Engine.get_physics_frames()-_last_impact<24: return
		_last_impact = Engine.get_physics_frames()
		var dir := incoming.normalized()
		var info := {"player":_launch_credit,"environment":true,"kind":"collision","impact":"crash","source_name":"Collision"}
		var amount := clampf(speed*.055,12.,48.)
		if other.is_in_group("breakable_barrel"):
			other.hit(maxf(20.,amount),contact.get_position(),dir,info)
		# Resolve Human Bullet here before the contact is discarded on the next step.
		if is_instance_valid(_impact_fx) and self in _impact_fx.rider.sets.marked:
			var kit = _impact_fx.rider.sets
			kit.marked.erase(self)
			kit.pulse(2,global_position,height,146.)
			if enemy: kit.deal(other,65.,2)
			kit.deal(self,65.,2)
			return
		if enemy:
			other.hit(amount,other.global_position-Vector2.DOWN*(other.height+72.),dir,info)
			if not other.dead and other.has_method("stagger"): other.stagger(.15,dir*190.)
		hit(amount,global_position-Vector2.DOWN*(height+72.),dir,info)
		return


## Knocked off balance for a moment, pushed along `push` (pixels per second).
func stagger(seconds: float, push := Vector2.ZERO) -> void:
	if dead:
		return
	if impact_material=="boss":
		# Recoil the rig without displacing the arena boss or cancelling a telegraph.
		if push!=Vector2.ZERO: flash_tint(Color("ffc66a"),push.normalized(),2.4)
		stagger_timer = maxf(stagger_timer,minf(seconds,.10))
		_knock = Vector2.ZERO
		return
	var mass := .58 if impact_id in ImpactRules.HEAVY or armor>=.25 else .75 if is_elite else 1.
	var skid := terrain_kind in ["slime","ice"]
	var duration := seconds if seconds>0. else .2
	stagger_timer = maxf(stagger_timer,duration*(1.28 if skid and push!=Vector2.ZERO else 1.))
	_knock = push*mass*(1.8 if terrain_kind=="slime" else 1.32 if terrain_kind=="ice" else 1.)
	_launched = _knock.length_squared()>=380.*380.
	_launch_credit = Engine.get_physics_frames()-_credit_frame<=1


func _resume_frames() -> void:
	# Procedural rigs resume with the physics clock and have no frame clip.
	var frames := sprite.sprite_frames
	if frames and frames.has_animation(sprite.animation) and frames.get_frame_count(sprite.animation) > 0:
		sprite.play()


func _go_down() -> void:
	dead = true
	if frozen_time > 0.0:
		frozen_time = 0.0
		_resume_frames()
	walking = false
	_set_state(State.DOWN)
	nameplate.status = ""
	nameplate.hide()
	# Stop blocking movement and bullets while down.
	$FeetCollision.set_deferred("disabled", true)
	$Hitbox/Shape.set_deferred("disabled", true)
	$FeetHitbox/Shape.set_deferred("disabled", true)
	var tween := create_tween()
	_standing = sprite.transform
	if is_instance_valid(_impact_fx): _impact_fx.finish(self,tween)
	else: tween.tween_property(self, "modulate", Color(1, 0.3, 0.4, 0.0), 0.6)
	_on_eliminated()
	if respawn_time > 0.0:
		tween.tween_interval(respawn_time)
		tween.tween_callback(_come_back)
	elif has_meta("roster_id"):
		# A permanent wave kill must leave the physics, navigation and NPC
		# groups after its exit animation. Loot already lives in the world.
		tween.tween_interval(.25)
		tween.tween_callback(queue_free)


func _come_back() -> void:
	sprite.transform = _standing
	death_shift = Vector2.ZERO
	hit_numbers.clear()
	_plate_broken = false
	armor_break_timer = 0.
	blink_timer = 0.
	shake_timer = 0.
	hit_material.set_shader_parameter("flash_amount",0.)
	impact_critical = false
	impact_tier = 0
	_impact_fx = null
	_launched = false
	stagger_timer = 0.
	_knock = Vector2.ZERO
	confuse_timer = 0.0
	_hijacked = false
	infect_timer = 0.0
	deathmark_timer = 0.0
	global_position = home
	reset_physics_interpolation()
	on_piece = null
	_update_height()
	clear_light_buffs()
	health = max_health
	_burst_left = 0
	_rush_timer = 0.0
	nameplate.health = health
	nameplate.show()
	dead = false
	_set_state(State.WANDER)
	_stop()
	$FeetCollision.set_deferred("disabled", false)
	$Hitbox/Shape.set_deferred("disabled", false)
	$FeetHitbox/Shape.set_deferred("disabled", false)
	create_tween().tween_property(self, "modulate", Color(1, 1, 1, 1), 0.5)


func _draw() -> void:
	# A soft oval shadow under the feet.
	draw_set_transform(Vector2(0, -height), 0.0, Vector2(1.0, 0.4))
	draw_circle(Vector2.ZERO, 40.0, Color(0, 0, 0, 0.45))


## True if he has a walking-while-aiming animation to play (otherwise he runs in, then stands and fires).
func _can_aim_walk() -> bool:
	return aim_walk_anim != "" and sprite.sprite_frames != null and sprite.sprite_frames.has_animation(aim_walk_anim + "_" + facing)


# ---------------------------------------------------------------- the run (roguelike)

## He's down for good: tell the player (kill chips), the round director, and maybe drop a
## health pack or blow up (Chain Reaction).
func _on_eliminated() -> void:
	# Briefly summoned units never count toward wave completion or drop loot.
	if has_meta("borrowed"):
		return
	get_tree().call_group("undertakers", "remember_fallen", self)
	var info := _death_info
	_death_info = {}
	var p := get_tree().get_first_node_in_group("player")
	if p and p.has_method("on_kill"):
		p.on_kill(self, info)
	get_tree().call_group("run_director", "on_enemy_down", self)
	# Deathmark: blows up; Contagion: the parasite spreads and releases healing energy
	if deathmark_timer > 0.0:
		Explosion.blast(get_parent(), global_position, 170.0, 50.0 * Run.mult("ability_dmg"), Color(1.0, 0.2, 0.3),
			{"player": true, "ability": true, "kind": "ability", "source": "deathmark", "exclude": self, "stagger": 0.4, "knockback": 250.0})
	if infect_timer > 0.0:
		var near := []
		for n in get_tree().get_nodes_in_group("npc"):
			if n != self and n.get("dead") != true and n.global_position.distance_to(global_position) < 380.0:
				near.append(n)
		near.sort_custom(func(a, b): return a.global_position.distance_to(global_position) < b.global_position.distance_to(global_position))
		for k in mini(2, near.size()):
			near[k].infect(infect_dps, 6.0)
		if p and p.has_method("heal"):
			p.heal(p.max_health * 0.08)
	if Run.has("chain_reaction") and randf() < 0.25:
		Explosion.blast(get_parent(), global_position, 150.0, Run.power("chain_reaction"), Color(1.0, 0.45, 0.2),
			{"player": true, "kind": "chain_reaction", "exclude": self, "stagger": 0.3, "knockback": 200.0})
	var drops := _roll_pickups(randf(), randf())
	if not drops.is_empty():
		_drop_pickups.call_deferred(drops, position, height)


const TEMPORARY_BUFFS := ["speed", "gun", "shield", "cooldown", "light"]


func _buff_drop_chance() -> float:
	return .25 if is_elite else .05


func _roll_pickups(health_roll: float, buff_roll: float) -> Array:
	var drops := []
	if health_roll < drop_chance:
		drops.append("health")
	if buff_roll < _buff_drop_chance():
		drops.append(TEMPORARY_BUFFS.pick_random())
	return drops


# The cell may unload on the same frame as the fall. Defer creation too,
# so there is no orphaned pickup if the guard and its parent are freed.
func _drop_pickups(drops: Array, at: Vector2, lift: float) -> void:
	if not is_inside_tree():
		return
	for i in drops.size():
		var pack = load("res://scenes/pickups/buff.tscn").instantiate()
		pack.kind = drops[i]
		pack.respawn_time = 0.0
		pack.lifetime = 20.0
		# Both pickups stay within reach even at the edge of a platform.
		pack.position = at + Vector2.RIGHT * (i - (drops.size() - 1) * .5) * 78
		pack.lift = lift
		get_parent().add_child(pack)


# ---------------------------------------------------------------- Neural Augments used on him

func _update_augment_marks(delta: float) -> void:
	deathmark_timer = maxf(deathmark_timer - delta, 0.0)
	armor_break_timer = maxf(armor_break_timer - delta, 0.0)
	# Contagion: damage over time (counts as the player's ability)
	if infect_timer > 0.0 and not dead:
		infect_timer -= delta
		_infect_tick += delta
		if _infect_tick >= 0.5:
			_infect_tick -= 0.5
			hit(infect_dps * 0.5, global_position - Vector2(0, 110), Vector2.ZERO, {"player": true, "ability": true, "kind": "ability", "source": "contagion", "infect": true})
	# confused / hijacked: his target is another enemy (or an illusion) instead of you
	if confuse_timer > 0.0 and not dead:
		confuse_timer -= delta
		if confuse_timer <= 0.0:
			_hijacked = false
			player = get_tree().get_first_node_in_group("player")
			modulate = Color(1, 1, 1, modulate.a)
		else:
			var best: Node2D = null
			var best_d := 900.0
			for n in get_tree().get_nodes_in_group("npc") + get_tree().get_nodes_in_group("decoy"):
				if n == self or n.get("dead") == true:
					continue
				var d: float = n.global_position.distance_to(global_position)
				if d < best_d:
					best_d = d
					best = n
			if best:
				if player != best:
					player = best
					if state != State.CHASE:
						_see_player_at()
						_set_state(State.CHASE)
			modulate = Color(0.85, 0.5, 1.0, modulate.a) if _hijacked else Color(1.0, 0.6, 0.85, modulate.a)


## False Reality: confused for this long (keeps refreshing while he's in the field).
func confuse(seconds: float) -> void:
	if dead:
		return
	confuse_timer = maxf(confuse_timer, seconds)


## Neural Hijack: fights on your side for a while.
func hijack(seconds: float) -> void:
	if dead:
		return
	_hijacked = true
	preload("res://scripts/effects/status_fx.gd").attach(self, "neural_hijack")
	confuse_timer = maxf(confuse_timer, seconds)


## Contagion: a parasite that hurts him over time.
func infect(dps: float, seconds: float) -> void:
	if dead:
		return
	infect_dps = maxf(infect_dps, dps)
	infect_timer = maxf(infect_timer, seconds)
	Run.mastery.session.infected(self)
	preload("res://scripts/effects/status_fx.gd").attach(self, "contagion")
