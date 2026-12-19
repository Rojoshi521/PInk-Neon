extends CharacterBody2D
## Shared player movement, equipment and animation for the playable roster.
##
## Anything marked @export shows up in Godot's Inspector panel when you click
## the Player node, so you can tweak these numbers without touching code.

const Pace = preload("res://scripts/pace.gd")

@export_group("Movement")
@export var walk_speed: float = 150.0 * Pace.MOVEMENT    ## Pixels per second.
@export var sprint_speed: float = 320.0 * Pace.MOVEMENT  ## While holding Space after a dash.
@export var crouch_speed: float = 70.0 * Pace.MOVEMENT   ## While holding Alt.
@export var acceleration: float = 2200.0 ## How quickly he gets up to speed.
@export var friction: float = 2600.0     ## How quickly he stops when you let go.

@export_group("Dash")
@export var dash_speed: float = 800.0 * Pace.MOVEMENT
@export var dash_time: float = 0.16      ## How long one dash lasts, in seconds.
@export var dash_cooldown: float = 0.6   ## Seconds before you can dash again.
@export var dash_trail: bool = true      ## Leave fading afterimages behind while dashing.

@export_group("Facing")
## With no weapon out: on = face the mouse, off = face the way you walk.
## With a weapon out he always faces the mouse (that's where he's aiming).
@export var face_mouse_when_unarmed: bool = false

@export_group("Animation")
## The movement speed the walk animation was drawn for. Walking faster or slower
## than this speeds the steps up or slows them down so the feet don't slide.
@export var walk_anim_match_speed: float = 200.0
## If a direction has no art yet, borrow the opposite side's art flipped.
@export var mirror_missing_directions: bool = true

@export_group("Health")
@export var max_health: float = 150.0
@export var restart_delay: float = 3.0      ## Seconds after going down before the level restarts.
@export var hit_blink_time: float = 0.12    ## How long he blinks red when shot.
@export var hit_blink_strength: float = 0.7 ## 0 = no red, 1 = solid red.
@export var hit_shake_time: float = 0.2
@export var hit_shake_strength: float = 5.0
@export var brightness: float = 1.35       ## Makes him stand out in the dark (1 = as drawn).

@export_group("Buffs")
@export var heal_amount: float = 60.0         ## Green health pack: how much it heals.
@export var speed_boost: float = 1.35         ## Orange: movement speed is multiplied by this...
@export var speed_boost_time: float = 10.0    ## ...for this many seconds.
@export var rapid_fire: float = 0.6           ## Red: time between shots is multiplied by this (smaller = faster)...
@export var rapid_fire_time: float = 12.0     ## ...for this many seconds.
@export var shield_amount: float = 75.0       ## Blue: damage the shield soaks up before your health...
@export var shield_time: float = 20.0         ## ...and how long it lasts if it isn't used up.
@export var cooldown_boost: float = 0.3       ## Purple: dash cooldown is multiplied by this (smaller = faster)...
@export var cooldown_boost_time: float = 12.0 ## ...for this many seconds.
@export var light_resist: float = 0.4         ## Pink: damage from light is multiplied by this...
@export var light_resist_time: float = 20.0   ## ...for this many seconds. (Nothing hurts with light yet.)

@export_group("Light Debuffs")
## What standing in a coloured light does to you (see scripts/light_effects.gd).
@export var light_ward: float = 0.5            ## Pink: your NEXT light debuff is multiplied by this (0.5 = half as bad).
@export var light_damage: float = 10.0         ## Red: damage.
@export var light_slow: float = 0.35           ## Orange: how much slower you move (0.35 = 35% slower)...
@export var light_slow_time: float = 4.0       ## ...for this many seconds.
@export var light_range_cut: float = 0.5       ## Blue: how much shorter your bullets fly (0.5 = half as far)...
@export var light_range_time: float = 6.0      ## ...for this many seconds.
@export var light_cooldown_slow: float = 2.0   ## Purple: your dash takes this many times longer to recharge...
@export var light_cooldown_time: float = 6.0   ## ...for this many seconds.
## Green puts your gun away. It's resisted if your light protection makes it this weak or weaker
## (the pink buff pickup does; a pink light's ward alone doesn't).
@export var light_holster_resist: float = 0.45

@export_group("Shooting")
@export var screen_shake: bool = true
@export var shell_casings: bool = true
## Walking speed while holding right click to aim (1 = full speed, 0.5 = half).
@export var aim_move_speed: float = 0.7
## How quickly the spread cone tightens when you aim (and widens when you stop).
@export var aim_tighten_speed: float = 10.0

@export_group("Aim Cone")
@export var show_aim_cone: bool = true
var aim_cone_color: Color
@export_range(0.0, 1.0) var aim_cone_opacity: float = 0.07 ## How see-through the cone is.

@export_group("Ammo & Crits")
@export var pistol_mag := 12           ## Rounds in a magazine.
@export var rifle_mag := 30
@export var pistol_reload := 1.1       ## Seconds to reload (R, or automatically when empty).
@export var rifle_reload := 1.7
@export var crit_chance := 0.05        ## Chance for a critical hit (0.05 = 5%).
@export var crit_multiplier := 2.0     ## A critical hit does this many times the damage.

@export_group("Shield & Armor")
@export var base_shield := 50.0        ## Your own shield. It soaks damage first and refills on its own.
@export var shield_delay := 3.5        ## Seconds without being hit before it starts refilling.
@export var shield_regen := 20.0       ## How fast it refills (points per second).

@export_group("Light Exposure")
@export var exposure_rate := 22.0      ## How fast exposure builds while standing in coloured light (full = 100).
@export var exposure_decay := 18.0     ## How fast it drains in the dark.
@export var overexposed_mult := 1.5    ## At full exposure, light effects on you are this much stronger.

const Explosion = preload("res://scripts/effects/explosion.gd")
const MuzzleFlash = preload("res://scripts/effects/muzzle_flash.gd")
const AimCone = preload("res://scripts/aim_cone.gd")
const Bullet = preload("res://scripts/effects/bullet.gd")
const ShellCasing = preload("res://scripts/effects/shell_casing.gd")
const DamageNumber = preload("res://scripts/effects/damage_number.gd")
const FloatText = preload("res://scripts/effects/float_text.gd")
const Walkable = preload("res://scripts/walkable.gd")

## Paints the sprite toward a solid color (the red blink when hit).
@onready var mastery_aura := preload("res://scripts/effects/mastery_aura.gd").new()
@onready var regalia := preload("res://scripts/effects/mastery_look.gd").new()

# Handling shared by animation slot. Run.CHARACTERS supplies each weapon's profile.
#   automatic:   true = hold the button to keep firing, false = one click per shot
#   hip_spread:  inaccuracy when NOT aiming, in degrees either side of the aim direction
#   aim_spread:  inaccuracy while holding right click
#   move_spread: extra inaccuracy while walking (half as much while aiming)
#   bloom:      extra spread added by each shot (rapid fire gets less accurate)
#   max_bloom:   the most extra spread rapid fire can add
#   bloom_recovery: how quickly that extra spread goes away (degrees per second)
#   recoil:      how far (pixels) he jerks back per shot
#   shake:       screen shake per shot
#   flash_size:  size of the muzzle flash
const SLOT_STATS := {
	"pistol": {"automatic": false, "hip_spread": 8.0, "aim_spread": 1.0,
		"move_spread": 4.0, "bloom": 2.0, "max_bloom": 4.0, "bloom_recovery": 6.0,
		"recoil": 7.0, "shake": 4.0, "flash_size": 0.8, "bullet_speed": 2600.0,
		"shell_length": 6.0},
	"rifle": {"automatic": true, "hip_spread": 11.0, "aim_spread": 1.5,
		"move_spread": 5.0, "bloom": 1.4, "max_bloom": 4.5, "bloom_recovery": 6.0,
		"recoil": 5.0, "shake": 3.0, "flash_size": 1.15, "bullet_speed": 3200.0,
		"shell_length": 9.0},
}

# Original art fallback (480 wide, feet at y=426). New frames carry their own anchors.
const MUZZLE := {
	"pistol": {"e": Vector2(393, 72), "se": Vector2(363, 98), "s": Vector2(240, 100),
		"sw": Vector2(138, 120), "w": Vector2(81, 76), "nw": Vector2(96, 68),
		"n": Vector2(240, 80), "ne": Vector2(378, 52)},
	"rifle": {"e": Vector2(460, 93), "se": Vector2(434, 122), "s": Vector2(308, 143),
		"sw": Vector2(86, 163), "w": Vector2(13, 100), "nw": Vector2(55, 96),
		"n": Vector2(143, 70), "ne": Vector2(401, 61)},
}
# Facing these ways, the gun is in front of his body from the camera's view, so the
# flash should be drawn behind him.
const FLASH_BEHIND := ["n"]

# The 8 directions, in the order Godot measures angles (starting at "right",
# going clockwise). Animation names end with one of these, e.g. "idle_se".
const DIRECTIONS := ["e", "se", "s", "sw", "w", "nw", "n", "ne"]
const MIRROR := {"e": "w", "w": "e", "ne": "nw", "nw": "ne", "se": "sw", "sw": "se"}

# How far above his feet we aim from (roughly chest height on screen).
const AIM_HEIGHT := 110.0
# Where the camera sits above his feet (matches the Camera2D node in player.tscn).
const CAMERA_HEIGHT := -80.0

var facing := "s"
# The first slot always holsters. The character determines the remaining slots.
var weapon_slots: Array = [""]
var weapon_stats := {}
var weapon_index := 0:
	set(slot):
		weapon_index = clampi(slot, 0, weapon_slots.size() - 1)
var state := "idle"            # idle, walk, sprint, crouch, dash (shown on screen while testing)
var dash_timer := 0.0
var dash_cooldown_timer := 0.0
var dash_direction := Vector2.ZERO
var trail_timer := 0.0
var flow := preload("res://scripts/neon_flow.gd").new()
@onready var sets := preload("res://scripts/run/set_effects.gd").new()
@onready var impacts := preload("res://scripts/effects/combat_impact.gd").new()
@onready var flow_fx := preload("res://scripts/effects/flow_trail.gd").new()
const SLIDE_TIME := .38
var slide_left := 0.
var _slide_origin := Vector2.ZERO
var _slide_dir := Vector2.ZERO
var _slide_lock := 0.
var _dash_origin := Vector2.ZERO
var _dash_kind := ""
var _flow_hits := {}
var _thrust_origin := Vector2.ZERO
var velocity_origin := Vector2.ZERO

var fire_timer := 0.0
var aiming_down := false            # holding right click with a gun out
var base_spread := 6.0              # spread from aiming or not (glides between the two)
var bloom := 0.0                    # extra spread from shooting rapidly
var current_spread := 6.0           # total: what the cone shows and the bullets use (degrees)
var health := 150.0
var dead := false
var blink_timer := 0.0
var shake_timer := 0.0
var hurt_flash := 0.0               # 1 right after being hit, fades to 0 (the HUD's red screen flash)
var hitbox: Area2D
var feet_hitbox: Area2D
var hit_material: ShaderMaterial
var height := 0.0                   # how far up he is (standing on a ramp, stairs or platform), in screen pixels
var on_piece: Node = null:
	set(next):
		if on_piece == next:
			return
		if is_instance_valid(on_piece):
			for body in on_piece.supports:
				if is_instance_valid(body):
					remove_collision_exception_with(body)
		on_piece = next
		if on_piece:
			for body in on_piece.supports:
				add_collision_exception_with(body)
var buffs := {}                     # active buffs: name -> seconds left
var buff_lengths := {}              # name -> how long it lasts in full (for the HUD timers)
var shield := 0.0                   # your own shield (refills after a while without damage)
var reserves := preload("res://scripts/player_shields.gd").new()
var overshield: float:
	get:
		return reserves.total()
var overshield_timer: float:
	get:
		if reserves.stored > 0.0:
			return INF
		return maxf(reserves.timed_left if reserves.timed > 0.0 else 0.0,
				reserves.glow_left if reserves.afterglow > 0.0 else 0.0)
var shield_flash := 0.0             # 1 right after the shield blocks a hit, fades to 0 (the bubble flashes)
var hit_numbers := {}
var overheal := 0.0                 # Bonus health from Biological Overflow or Mutation
var base_max_health := 150.0        # max health before chips
var ammo := {}                      # weapon -> rounds left in the magazine
var _opener_spent := {}             # unlimited ammo keeps the magazine full after its first shot
var reload_timer := 0.0             # > 0 while reloading
var reload_length := 1.0
var invulnerable := 0.0             # seconds he can't be hurt (dashing, Blink)
var terrain_kind := ""
var grind_direction := Vector2.ZERO
var wall_direction := Vector2.ZERO
var wall_distance := 0.
var _wall_origin := Vector2.ZERO
var _wall_inward := 1.
var _wall_slope := 0.
@onready var grind_skate := preload("res://scripts/map/grind_skate.gd").new()
var _street_lift := 0.
var steam_hidden := false
var steam_revealed := false


func terrain_attack() -> void:
	if terrain_kind=="steam":
		steam_revealed = true
		steam_hidden = false


var invisible: bool:
	get:
		return steam_hidden or passives.shadow > 0.0
var dash_charges := 1
var dash_charge_timer := 0.0        # counts down to the next dash charge
var exposure := 0.0                 # 0-100: builds up while standing in coloured light
var overexposed := false
var in_light := false
var decontaminated := 0.
var breach_ready := false
var _lit_before_travel := false
var statuses := {}                  # bleed / poison -> [damage per second, seconds left]
var _status_sources := {}           # Keep labels even after the attacker leaves the scene.
var abilities: Node                 # the four abilities (scripts/player_abilities.gd)
var passives := preload("res://scripts/player_passives.gd").new()
@onready var gold_fx := preload("res://scripts/run/gold_effects.gd").new()
@onready var sfx := preload("res://scripts/player_audio.gd").new()
@onready var trio := preload("res://scripts/trio.gd").new()
var _since_hit := 99.0              # seconds since he last took damage
var _symbiosis_charge := 0.0        # base shield restored toward the next 10 points
var _momentum := 0                  # Momentum chip: stacks of extra damage
var _momentum_timer := 0.0
var _move_time := 0.0               # Momentum Drive: seconds of moving without stopping
var _fire_slow := 0.0               # moves a little slower right after a shot
var _status_tick := 0.0
var _vaulting := false
var _vault_lift := 0.0              # how high he is in the air mid-vault (drawn only)
var _ghosting := false              # Temporarily ignore enemy collisions during a dash.
var _dash_hit := []                 # enemies this Impact Dash already hit
var _round_flags := {}              # once-a-round chips already used
# colour synergies (see scripts/run/synergies.gd)
var _blood_rush := 0                # red Advanced: stacks of +5% fire rate
var _blood_rush_timer := 0.0
var _crit_count := 0                # red Major: every 10th crit explodes
var onslaught := 0                  # red Ascension: stacks (30 = go)
var onslaught_time := 0.0
var _engine := 0.0                  # orange Advanced: 0-1 momentum (up to +25% speed)
var phantom_charge := 0.0           # orange Ascension: 0-1 (full = next dash starts Phantom Mode)
var phantom_time := 0.0
var _trail_drop := 0.0
var _reactive_stacks: Array = []    # blue Advanced: seconds left on each stack
var reservoir := 0.0                # blue Major: 0-100, full = shockwave
var aegis_charge := 0.0             # blue Ascension: 0-1
var aegis_time := 0.0
var _aegis_absorbed := 0.0
var immortal_reserve := 0.0         # green Ascension: 0-1, full = Rebirth is ready
var rebirth_time := 0.0
var sovereign_charge := 0.0         # pink Ascension: 0-1, full = Spectrum Overdrive ready (G)
var sovereign_time := 0.0
# Neural Augments (scripts/player_abilities.gd) that change him for a while
var last_light_color := ""          # Spectral Pulse: the last light colour he stood in
var refraction_time := 0.0          # Refraction: bad light gives its good side instead
var mirror_time := 0.0              # Mirror Field: shots bounce back
var surge_shield_time := 0.0        # Shield Surge: shield refills even while hit
var surge_time := 0.0               # Adrenal Surge
var surge_amt := 0.0
var mutation_time := 0.0            # Mutation: bonus health that damage dealt tops up
var velocity_time := 0.0            # Velocity: fast, no firing slowdown, damaging trail
var storm_time := 0.0               # Bullet Storm: faster fire, no ammo used
var _hot_left := 0.0                # Cellular Repair: health still to come...
var _hot_rate := 0.0                # ...per second
var _history: Array = []            # Deja Vu: where he was, every 0.1 s, for the last few seconds
var _hist_tick := 0.0
var _slamming := false
# Equipment effects on him
var life_support_time := 0.0        # Life Support Module: the next killing blow is stopped
var thrust_time := 0.0              # Thruster Pack: faster, flies over low walls
var _thrust_skips := []
var _thrust_clear := Vector2.ZERO
var _thrust_surface: Node
var debuffs := {}                 # light debuffs: name (slow, short_range, slow_dash) -> seconds left
var debuff_lengths := {}
var debuff_strength := {}           # name -> how strong (after protection)
var warded := false                 # a pink light: the next light debuff is weaker
var aim_override = null             # tests: aim here instead of at the mouse
var _rail_time := 0.
var _rail_start := Vector2.ZERO
var _rail_end := Vector2.ZERO

@onready var sprite: AnimatedSprite2D = $Sprite
@onready var motion := preload("res://scripts/rider_motion.gd").new()
@onready var base_scale: Vector2 = sprite.scale


func _ready() -> void:
	add_to_group("player")
	add_child(grind_skate)
	move_child(grind_skate,sprite.get_index())
	health = max_health
	# The hitbox: his body as drawn, on layer 2 (what bullets look for).
	hitbox = Area2D.new()
	hitbox.name = "Hitbox"
	hitbox.collision_layer = 2
	hitbox.collision_mask = 0
	hitbox.monitoring = false
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(56, 175)
	shape.shape = rect
	shape.position = Vector2(0, -92)
	hitbox.add_child(shape)
	add_child(hitbox)
	# where bullets hit him: around his feet, on the floor (layer 4) - see bullet.gd
	feet_hitbox = Area2D.new()
	feet_hitbox.name = "FeetHitbox"
	feet_hitbox.collision_layer = 8
	feet_hitbox.collision_mask = 0
	feet_hitbox.monitoring = false
	var fshape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 34.0
	fshape.shape = circle
	fshape.scale = Vector2(1, 0.5)
	feet_hitbox.add_child(fshape)
	add_child(feet_hitbox)
	hit_material = ShaderMaterial.new()
	hit_material.shader = preload("res://scripts/shaders/rider.gdshader")
	sprite.material = hit_material
	sprite.add_child(motion)
	motion.use_parent_material = true
	motion.scale = Vector2.ONE*2.
	motion.self_modulate = Color(brightness,brightness,brightness)
	add_child(mastery_aura)
	regalia.attach(sprite)
	Run.mastery.changed.connect(_wear)
	sprite.self_modulate = Color(brightness, brightness, brightness)
	passives.name = "Passives"
	add_child(passives)
	add_child(sfx)
	add_child(flow_fx)
	move_child(flow_fx,sprite.get_index())
	flow.promoted.connect(_flow_rank)
	add_child(gold_fx)
	add_child(trio)
	trio.signature_triggered.connect(motion.signature)
	Run.character_changed.connect(_apply_character)
	_apply_character()
	var cone := AimCone.new()
	cone.name = "AimCone"
	add_child(cone)
	move_child(cone, 0) # first child = drawn first = behind his sprite
	var aura := preload("res://scripts/effects/buff_aura.gd").new()
	aura.name = "BuffAura"
	aura.player = self
	add_child(aura)     # last child = drawn over his sprite
	# the run: chips change his stats and augments provide combat abilities
	base_max_health = max_health
	_apply_run_stats(true)
	Run.chips_changed.connect(_apply_run_stats.bind(false))
	Run.skills_changed.connect(_skills_changed)
	abilities = preload("res://scripts/player_abilities.gd").new()
	abilities.name = "Abilities"
	abilities.player = self
	add_child(abilities)
	add_child(sets)
	add_child(impacts)
	var inventory := preload("res://scripts/run/run_inventory.gd").new()
	inventory.name = "RunInventory"
	inventory.abilities = abilities
	add_child(inventory)


func _wear(hero: String):
	if hero!=Run.character: return
	Run.mastery.style(hit_material,hero,Run.mastery.worn(hero,Run.mastery.Slot.OUTFIT))
	mastery_aura.configure(hero,Run.mastery.worn(hero,Run.mastery.Slot.AURA))
	regalia.wear(hero,Run.mastery.worn(hero,Run.mastery.Slot.OUTFIT),Run.mastery.worn(hero,Run.mastery.Slot.WEAPON))
	var cone := get_node_or_null("AimCone")
	if cone: cone.reticle.queue_redraw()

func _apply_character() -> void:
	flow.reset()
	if sets.is_node_ready(): sets.sync()
	_wear(Run.character)
	# The player already exists when the run's character picker opens.
	# New scenes (including later rounds) also need the selected frames.
	var character: Dictionary = Run.CHARACTERS[Run.character]
	shield = max_shield()
	aim_cone_color = character.cone
	var equipped := weapon()
	weapon_slots = [""] + character.weapons.keys()
	weapon_index = weapon_slots.find(equipped) if equipped in weapon_slots else 1
	passives.reset()
	trio.reset()
	if trio.specialized():
		weapon_index = 1
	fire_timer = 0.0
	reload_timer = 0.0
	_history.clear() # Deja Vu cannot restore a previous character's inventory.
	var previous := ammo
	ammo = {}
	weapon_stats.clear()
	for w in character.weapons:
		weapon_stats[w] = SLOT_STATS[w].merged(character.weapons[w])
		if not trio.specialized():
			ammo[w] = previous.get(w, mag_size(w))
	var frames: SpriteFrames = load(character.frames)
	motion.configure(Run.character,frames)
	if sprite.sprite_frames != frames:
		sprite.sprite_frames = frames
	update_animation(0.0)
	if not sprite.is_playing():
		sprite.play()


func weapon() -> String:
	return weapon_slots[weapon_index]


func weapon_range() -> float:
	var reach: float = weapon_stats[weapon()].range
	if debuffs.has("short_range"):
		reach *= 1.0 - debuff_strength.get("short_range", 0.0)
	return reach


func _unhandled_input(event: InputEvent) -> void:
	# The mouse wheel sends a quick press+release, so it's handled here
	# rather than checked once per frame.
	var step := int(event.is_action_pressed("weapon_next")) - int(event.is_action_pressed("weapon_prev"))
	if step != 0:
		weapon_index = posmod(weapon_index + step, weapon_slots.size())
		reload_timer = 0.0
		motion.shot = 0.
		passives.draw_weapon(weapon())


func _physics_process(delta: float) -> void:
	decontaminated = maxf(0.,decontaminated-delta)
	if not is_instance_valid(on_piece) and on_piece != null:
		on_piece = null
		_update_height()
	_update_hurt(delta)
	if dead:
		grind_skate.hide()
		return
	Run.mastery.session.step(delta,trio.heat)
	_update_buffs(delta)
	var boosted := (thrust_time>0. or velocity_time>0.) and velocity.length_squared()>1600.
	flow.tick(delta,_vaulting or grind_direction!=Vector2.ZERO or slide_left>0. or dash_timer>0. or boosted)
	_slide_lock = maxf(0.,_slide_lock-delta)
	# A direction from WASD. Diagonals are automatically the same speed as straight lines.
	var input_dir := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	var screen_input := input_dir
	# A keyboard diagonal is 45 degrees, a city avenue is 2:1. Follow
	# its actual slope when sprinting down the center of a through lane.
	if Input.is_action_pressed("sprint") and absf(input_dir.x)>.6 and is_equal_approx(absf(input_dir.x),absf(input_dir.y)) and not Input.is_action_pressed("aim") and not Input.is_action_pressed("crouch"):
		var director := get_tree().get_first_node_in_group("run_director")
		if director and director.has_method("street_heading"):
			input_dir = director.street_heading(self,input_dir)
	# On stairs: push toward where the stairs go on screen to climb them, back to come down
	# (on the floor the stairs run a different way than they look, because they rise as they go).
	var stairs := Walkable.stairs_for(get_tree(), global_position, on_piece, input_dir)
	if stairs != null:
		input_dir = stairs.guided_input(global_position, input_dir)
	var crouching := Input.is_action_pressed("crouch")
	# Right click with a gun out = aiming. You can't sprint while aiming.
	aiming_down = Input.is_action_pressed("aim") and weapon() != "" and not crouching
	var sprinting := Input.is_action_pressed("sprint") and input_dir != Vector2.ZERO and not crouching and not aiming_down

	motion.brake(input_dir,velocity,sprint_speed)
	_update_run(delta, crouching)
	if sets.enabled: sets.motion(delta,sprinting and not _vaulting,input_dir)
	if _vaulting:
		if state == "wall":
			update_facing(dash_direction)
			update_shooting(delta)
			passives.frame_targets(delta)
		elif state not in ["sprint","dash"]:
			update_facing(screen_input)
		update_animation(delta)
		return
	grind_direction = Vector2.ZERO
	_street_lift = 0.
	if Input.is_action_just_pressed("vault") and dash_timer <= 0.0 and thrust_time <= 0 and slide_left<=0.:
		if _try_vault(input_dir):
			return

	if Input.is_action_just_pressed("dash") and dash_charges > 0 and dash_timer <= 0.0:
		start_dash(input_dir)

	# Detect the sprint-to-crouch transition even when input lands between physics ticks.
	if crouching and state=="sprint" and dash_timer<=0. and _slide_lock<=0. and thrust_time<=0. and terrain_kind!="rail" and velocity.length()>sprint_speed*.58:
		_slide_origin = global_position
		_slide_dir = velocity.normalized()
		slide_left = SLIDE_TIME
		_slide_lock = .85
		flow_fx.skid()
	if dash_timer > 0.0:
		dash_timer -= delta
		velocity = dash_direction * dash_speed * Run.mult("dash_dist")
		state = "dash"
		_update_dash_hits()
	elif slide_left>0.:
		state = "slide"
		if input_dir.dot(_slide_dir)>.1:
			_slide_dir = _slide_dir.slerp(input_dir.normalized(),minf(1.,delta*4.))
		velocity = _slide_dir*sprint_speed*flow.SPEED[flow.rank]*lerpf(.72,1.56,slide_left/SLIDE_TIME)
	else:
		var target_speed := walk_speed
		if crouching:
			target_speed = crouch_speed
		elif sprinting:
			target_speed = sprint_speed
			if sets.pair(17): target_speed *= 1.15
		elif aiming_down:
			target_speed = walk_speed * (1.0 - 3.0 * Run.power("strafe") if Run.has("strafe") else aim_move_speed)
		target_speed *= _speed_mods(input_dir)
		var slow: float = debuff_strength["slow"] if debuffs.has("slow") else 0.0
		if debuffs.has("lab_slow"):
			slow = maxf(slow, debuff_strength["lab_slow"])
		if debuffs.has("techie_slow"):
			slow = maxf(slow, debuff_strength["techie_slow"])
		if debuffs.has("ferret_slow"):
			slow = maxf(slow, debuff_strength["ferret_slow"])
		if debuffs.has("spotlight_slow"):
			slow = maxf(slow, debuff_strength["spotlight_slow"])
		# A sprint should still escape stacked slows, even in slime.
		var mobility := (1.0-slow)*(.54 if terrain_kind=="slime" else 1.)
		target_speed *= maxf(.60,mobility) if sprinting else mobility
		var grip := .14 if terrain_kind=="ice" else 1.
		if input_dir != Vector2.ZERO:
			velocity = velocity.move_toward(input_dir * target_speed, acceleration * delta * grip)
		else:
			velocity = velocity.move_toward(Vector2.ZERO, friction * delta * grip)
		if crouching:
			state = "crouch"
		elif sprinting:
			state = "sprint"
		elif velocity.length() > 10.0:
			state = "walk"
		else:
			state = "idle"

	if on_piece!=null and Input.is_action_just_pressed("vault") and screen_input!=Vector2.ZERO and state not in ["dash","slide"] and thrust_time<=0.:
		var toward := screen_input.normalized()
		if not _can_step(toward*18.):
			_hop_down(toward)
			if _vaulting:
				return
	if terrain_kind=="rail":
		var street = get_tree().get_first_node_in_group("street_terrain")
		if street and street.ride!=Vector2.INF and dash_timer<=0 and delta>0:
			grind_direction = street.rail_start.direction_to(street.ride)
			var gap := global_position.distance_to(street.ride)
			_street_lift = street.Grind.RIDE_HEIGHT*smoothstep(0.,.085,grind_skate.clock+delta)*smoothstep(0.,120.,gap)
			velocity = street.grind_step(global_position,delta)/delta
			state = "sprint"
	_keep_off_ledges(delta)
	var before := global_position
	var approach := velocity.length()
	move_and_slide()
	_update_height(before)
	if state=="dash":
		if flow.drive>0. and not before.is_equal_approx(global_position):
			_flow_slash(before)
		if get_slide_collision_count()>0:
			_check_dash_exit(before)
		else:
			_dash_clear = before
			_dash_deck = on_piece
		if dash_timer<=0. and _dash_kind!="":
			_end_dash()
	elif state=="slide":
		slide_left = maxf(0.,slide_left-delta)
		if get_slide_collision_count()>0 and get_position_delta().length()<2.:
			slide_left = 0.
		if slide_left<=0. and global_position.distance_to(_slide_origin)>48.:
			flow.finish("Slide")
	elif get_slide_collision_count()>0 and input_dir!=Vector2.ZERO and not crouching and thrust_time<=0:
		if _try_vault(input_dir,true):
			return
		if not stairs and terrain_kind != "rail" and not aiming_down:
			_slide_past_corner(before, input_dir, approach*delta)
	_unwedge(delta, input_dir)
	update_facing(screen_input)
	update_shooting(delta)
	update_animation(delta)
	passives.frame_targets(delta)
	update_trail(delta)


# Preserve momentum on glancing bumps and steer around short prop corners.
# Only assist when a short clear route resumes the requested heading.
func _slide_past_corner(before: Vector2, forward: Vector2, stride: float) -> void:
	var travelled := before.distance_to(global_position)
	if stride < .1 or travelled >= stride*.65:
		return
	var hit := get_last_slide_collision()
	if not hit or not hit.get_collider() is StaticBody2D or hit.get_collider().name == "MapEdge":
		return
	var tangent := hit.get_normal().orthogonal()
	if tangent.dot(forward) < 0.:
		tangent = -tangent
	for side in [tangent,-tangent]:
		if side.dot(forward) < -.05: continue
		var offset: Vector2 = side*minf(75.,45.+stride)
		var probe := global_transform.translated(offset)
		if test_move(global_transform,offset) or test_move(probe,forward*42.): continue
		var motion: Vector2 = side*(stride-travelled)*.85
		if not _can_step(motion): continue
		var start := global_position
		move_and_collide(motion)
		_update_height(start)
		return


# Keep a clear fallback before the dash enters a tight corner. The exit
# must remain on the same surface, never across a wall or down a ledge.
var _dash_clear := Vector2.INF
var _dash_deck: Node


func _check_dash_exit(before: Vector2):
	if _dash_clear==Vector2.INF or _dash_deck!=on_piece:
		_dash_clear = before
		_dash_deck = on_piece
	var trapped := true
	for i in 8:
		var offset := Vector2.RIGHT.rotated(i*TAU/8.)*Vector2(36,18)
		if _can_step(offset) and not test_move(global_transform,offset):
			trapped = false
			break
	if trapped:
		global_position = _dash_clear
		velocity = Vector2.ZERO
		if dash_timer>0:
			dash_timer = 0.
			_end_dash()
		_update_height()
	else:
		_dash_clear = before


var _wedged_time := 0.0
var _wedged_at := Vector2.INF

## A safety net: jammed between two things (a dash into a gap narrower than him, say) he can't
## move whichever way he pushes - he only jitters on the spot. After half a second of that, he's
## set down at the nearest spot where his feet fit.
func _unwedge(delta: float, input_dir: Vector2) -> void:
	if input_dir == Vector2.ZERO or on_piece != null or get_slide_collision_count() == 0:
		_wedged_time = 0.0
		_wedged_at = Vector2.INF
		return
	if _wedged_at == Vector2.INF or global_position.distance_to(_wedged_at) > 4.0:
		_wedged_at = global_position
		_wedged_time = 0.0
		return
	_wedged_time += delta
	if _wedged_time < 0.5:
		return
	_wedged_time = 0.0
	_wedged_at = Vector2.INF
	var feet := get_node_or_null("FeetCollision") as CollisionShape2D
	if feet == null:
		return
	var q := PhysicsShapeQueryParameters2D.new()
	q.shape = feet.shape
	q.collision_mask = collision_mask
	q.exclude = [get_rid()]
	var space := get_world_2d().direct_space_state
	# Pushing against a wall is normal. Only relocate feet trapped inside a solid.
	q.transform = feet.global_transform
	if space.intersect_shape(q, 1).is_empty():
		return
	for r in range(12, 132, 12):
		for k in 16:
			var spot := global_position + Vector2.RIGHT.rotated(k * TAU / 16.0) * Vector2(r, r * 0.5)
			q.transform = Transform2D(0.0, feet.scale, 0.0, spot)
			if space.intersect_shape(q, 1).is_empty():
				global_position = spot
				return


func _keep_off_ledges(delta: float) -> void:
	if _rail_time>0.:
		_rail_time = maxf(0.,_rail_time-delta)
		queue_redraw()
	var step := velocity*delta
	if step.is_zero_approx() or _can_step(step):
		return
	if on_piece!=null:
		# Slide parallel to the actual isometric rim. Dropping a screen
		# axis here makes diagonal edges alternate between stop and go.
		var rail: PackedVector2Array = on_piece.rail_at(global_position,global_position+step+step.normalized()*6.)
		if not rail.is_empty():
			_show_rail(rail)
			var tangent := rail[0].direction_to(rail[1])
			var slide := velocity.project(tangent)
			velocity = slide if slide.length_squared()>1. and _can_step(slide*delta) else Vector2.ZERO
			return
	if step.x!=0. and _can_step(Vector2(step.x,0.)):
		velocity.y = 0.
	elif step.y!=0. and _can_step(Vector2(0.,step.y)):
		velocity.x = 0.
	else:
		velocity = Vector2.ZERO


# A short light strip at the contact point, with no physics body or ray mask.
func _show_rail(rail: PackedVector2Array) -> void:
	_rail_start = rail[2]+(rail[0]-rail[2]).limit_length(68.)
	_rail_end = rail[2]+(rail[1]-rail[2]).limit_length(68.)
	_rail_start.y -= on_piece.edge_height(_rail_start)
	_rail_end.y -= on_piece.edge_height(_rail_end)
	_rail_time = .24
	queue_redraw()


## Drop off the edge of the stairs/landing onto clear ground just past it, in direction 'dir'.
func _hop_down(dir: Vector2) -> void:
	if dir == Vector2.ZERO:
		return
	var space := get_world_2d().direct_space_state
	var shape := CircleShape2D.new()
	shape.radius = 36.0
	for dist in [40.0, 60.0, 85.0, 115.0, 150.0]:
		var spot: Vector2 = global_position + dir * dist
		if Walkable.level_height(get_tree(), spot, null)[1] != null:
			continue                       # still over some stairs
		if on_piece.height_at(spot) >= 0.0 and not on_piece.get("open_below"):
			continue                       # still over this piece (under it is blocked)
		var q := PhysicsShapeQueryParameters2D.new()
		q.shape = shape
		q.transform = Transform2D(0.0, Vector2(1.0, 0.5), 0.0, spot)
		q.collision_mask = 1 | Walkable.GROUND_BLOCK_LAYER
		q.exclude = [get_rid()]
		if not space.intersect_shape(q, 1).is_empty():
			continue                       # something solid there
		traverse_to(spot,null,.26,28.,true,"Drop")
		return


func _can_step(step: Vector2) -> bool:
	var ahead := global_position + step + step.normalized() * 6.0
	var next := Walkable.level_height(get_tree(), ahead, on_piece)
	var h: float = next[0]
	if on_piece == null and next[1] != null and (next[1].district or next[1].district_lift > 0):
		return false
	if on_piece!=null:
		return _safe_exit(next,ahead)
	# steep stairs climb fast; a ledge or platform side is a much bigger jump than that
	return absf(h - height) <= 12.0 + 8.0 * (step.length() + 6.0)


# A ramp foot is an exit. Speed must never increase the permitted drop.
func _safe_exit(next: Array, spot: Vector2) -> bool:
	var other = next[1]
	if other==on_piece: return true
	if other!=null and on_piece.modular and other.modular:
		return on_piece.connections.has(other)
	var lip: Vector2 = on_piece.edge_near(spot)
	var rise: float = on_piece.edge_height(lip)
	if other==null: return rise<=8.
	return absf(rise-other.edge_height(other.edge_near(lip)))<=8.


func _update_height(before := Vector2.INF) -> void:
	var r := Walkable.level_height(get_tree(), global_position, on_piece)
	# A wall, moving body or collision recovery can redirect move_and_slide
	# after the prediction. Keep the last supported position in that case.
	if before!=Vector2.INF and on_piece!=null and not _safe_exit(r,global_position):
		global_position = before
		velocity = Vector2.ZERO
		return
	var new_height: float = r[0]
	on_piece = r[1]
	# On a piece: draw him over it (it's under or behind him). On the ground, the walls under
	# stairs and landings stop him (layer 16); up on a piece they don't.
	z_index = 1 if on_piece != null or thrust_time > 0 else 0
	collision_mask = 1 if on_piece != null else 1 | Walkable.GROUND_BLOCK_LAYER
	if not is_equal_approx(new_height, height):
		height = new_height
		hitbox.position.y = -height
		# the camera follows him up
		var cam := get_node_or_null("Camera2D") as Node2D
		if cam:
			cam.position.y = CAMERA_HEIGHT - height
		queue_redraw()


## Can he shoot right now? Needs a gun out, and not while sprinting, dashing or crouching
## (those poses don't show the gun raised).
func can_shoot() -> bool:
	return weapon() != "" and state not in ["sprint","dash","crouch","slide"]


func update_shooting(delta: float) -> void:
	# Carry the fractional tick into consecutive shots, never bank time while idle.
	var remaining := fire_timer - delta if fire_timer > 0.0 else 0.0
	fire_timer = remaining if remaining > 0.000001 else 0.0
	if trio.specialized():
		trio.recover(delta)
	if weapon() == "":
		return
	var stats: Dictionary = weapon_stats[weapon()]
	# Reloading: R, or automatically when the magazine runs dry.
	if reload_timer > 0.0:
		reload_timer -= delta
		if reload_timer <= 0.0:
			ammo[weapon()] = mag_size(weapon())
			sfx.cue("loaded")
			sets.reload_done()
	elif not trio.specialized() and Input.is_action_just_pressed("reload") and ammo.get(weapon(), 0) < mag_size(weapon()):
		start_reload()

	# Spread: tight while aiming, wide when not, plus extra from rapid fire that fades.
	var target_spread: float = (stats.aim_spread if aiming_down else stats.hip_spread) * Run.mult("spread")
	# Moving makes you less accurate: the faster you go (up to walking speed), the more.
	var move_amount := clampf(velocity.length() / walk_speed, 0.0, 1.0)
	target_spread += stats.move_spread * move_amount * (0.5 if aiming_down else 1.0)
	base_spread = lerpf(base_spread, target_spread, 1.0 - exp(-aim_tighten_speed * delta))
	bloom = move_toward(bloom, 0.0, stats.bloom_recovery * delta)
	current_spread = base_spread + bloom
	if aiming_down and Run.skill("zoom_lens"):
		current_spread *= .5
	if trio.hero == "hotwire":
		current_spread = Run.CLAMP_ARC * 0.5
	elif trio.hero == "swarm":
		current_spread = 18.0 if aiming_down else 28.0
	if sets.pair(7) and velocity.length_squared()>25. and trio.hero!="hotwire": current_spread *= .75

	if not can_shoot() or reload_timer > 0.0:
		return
	var wants_to_fire := Input.is_action_pressed("fire") if stats.automatic else Input.is_action_just_pressed("fire")
	if wants_to_fire and fire_timer == 0.0:
		if trio.specialized() and not trio.ready_to_attack():
			return
		if not trio.specialized() and ammo.get(weapon(), 0) <= 0:
			start_reload()
		else:
			fire(stats)
			if stats.automatic:
				fire_timer = maxf(0.0, fire_timer + remaining)


## A one-length arrow pointing the way he faces.
func facing_vector() -> Vector2:
	return Vector2.RIGHT.rotated(DIRECTIONS.find(facing) * PI / 4.0)


## The point in the world the mouse is over, ignoring screen shake (so shaking the
## camera doesn't jiggle his aim).
func aim_point() -> Vector2:
	if aim_override != null:
		return aim_override          # (tests aim without a mouse)
	var point := get_global_mouse_position()
	var cam := get_viewport().get_camera_2d()
	if cam != null:
		point -= cam.offset
	return point


## Where the barrel tip is right now, relative to his feet.
func muzzle_position() -> Vector2:
	if trio.specialized():
		return sprite.position + Vector2(0, -AIM_HEIGHT)
	if not MUZZLE.has(weapon()):
		return Vector2(0, -AIM_HEIGHT) # no gun: just use chest height
	# Firing can happen on the same tick as turning or switching weapons,
	# before update_animation has selected the new frame.
	var pose := "aim_" + weapon() + "_" + facing
	var frame := 0
	if sprite.animation == pose or sprite.animation == "aim_" + weapon() + "_walk_" + facing:
		pose = sprite.animation
		frame = sprite.frame
	if sprite.sprite_frames.has_animation(pose):
		var tex := sprite.sprite_frames.get_frame_texture(pose, frame)
		if tex.has_meta("effect_origin"):
			var origin: Vector2 = tex.get_meta("effect_origin")
			return origin * base_scale + sprite.position
	var px: Vector2 = MUZZLE[weapon()].get(facing, Vector2(240, 120))
	var local := (px - Vector2(240, 426)) * base_scale
	if sprite.flip_h:
		local.x = -local.x
	return local + sprite.position


# Shared by firing and the cone. Direction and distance are measured on
# the floor, while rate converts flight distance back to sprite height.
func shot_path(muzzle: Vector2) -> Dictionary:
	# Aim at the mouse. Bullets fly over the floor (see bullet.gd): work out the floor spot
	# under what the mouse points at and how high up it is, and let the bullet climb or drop
	# toward it - so you can shoot down from stairs and landings (or up at someone on them).
	var target := aim_point()
	var start_height := -muzzle.y                     # gun height, including how high he stands
	var chest := start_height - height
	if state == "wall":
		chest -= _vault_lift
	var target_height := chest
	var city = get_tree().get_first_node_in_group("mutation_city")
	var prop: Vector3 = city.aim(target) if city and city.live else Vector3.INF
	var on_enemy := false
	for npc in get_tree().get_nodes_in_group("npc"):
		if npc.get("dead") == true or npc.get("steam_hidden")==true:
			continue
		var nh: float = npc.get("height") if npc.get("height") != null else 0.0
		var feet: Vector2 = npc.global_position
		if absf(target.x - feet.x) < 56.0 and target.y < feet.y - nh + 14.0 and target.y > feet.y - nh - 210.0:
			target_height = chest + nh
			on_enemy = true
			break
	if not on_enemy and prop.is_finite():
		target = Vector2(prop.x,prop.y)
		target_height = prop.z
	# Aim at the hovering sprite while tracing the shot along the floor beneath it.
	for eye in get_tree().get_nodes_in_group("seer_drone"):
		var center: Vector2 = eye.global_position - Vector2.DOWN * eye.lift
		if eye.health > 0 and center.distance_to(target) <= 25.0:
			target_height = eye.lift
			target = center
			break
	var target_floor := target + Vector2(0.0, target_height)
	var start_floor := global_position + Vector2(muzzle.x, 0.0)
	if state == "wall":
		# On an angled edge the muzzle can project outside the cell. Move
		# its floor ray just inside, preserving the on-screen muzzle point.
		var edge_y := _wall_origin.y + (start_floor.x - _wall_origin.x) * _wall_slope
		var inset := _wall_inward*maxf(0.,(edge_y-start_floor.y)*_wall_inward+4.)
		start_floor.y += inset
		start_height += inset
	var to_target := target_floor - start_floor
	var dir := to_target.normalized()
	if to_target.length() < 40.0:
		dir = facing_vector()
	return {"direction":dir, "distance":to_target.length(), "floor":start_floor, "height":start_height,
		"rate":(target_height - start_height) / maxf(to_target.length(),60.)}


func fire(stats: Dictionary) -> void:
	if trio.specialized() and not trio.ready_to_attack():
		return
	if Run.character=="protagonist" and weapon()!="pistol": Run.mastery.session.pistol_only = false
	terrain_attack()
	fire_timer = (rapid_fire if has_buff("gun") else 1.0) / stats.shots_per_second / Run.mult("fire_rate") \
			/ (1.0 + 0.05 * _blood_rush) / (1.5 if onslaught_time > 0.0 else 1.0) / (1.75 if storm_time > 0.0 else 1.0)
	var w := weapon()
	if sets.enabled: fire_timer /= sets.rate()
	if trio.specialized():
		fire_timer /= trio.rate()
		if trio.hero == "hotwire":
			fire_timer /= 1.0 + Run.add("reload") * .5
	if passives.quickdraw > 0 and w == "rifle" and Run.skill("fast_cycle"):
		fire_timer /= 1.25
	if passives.shadow > 0 and Run.skill("night_blade"):
		fire_timer /= 1.2
	motion.fire(fire_timer,stats.recoil)
	sfx.attack(Run.character,w,trio.heat,fire_timer)
	var full_mag: bool = not trio.specialized() and ammo[w] == mag_size(w)
	var shot_mult := trio.spend() if trio.specialized() else _magazine_shot(w)
	if Run.skill("last_call") and ammo[w] == 0:
		shot_mult *= 2.
	if "gambler" in Run.gold:
		shot_mult *= randf_range(.25,4.)
	var sure_hit := (passives.primed and Run.skill("snap_shot")) or (full_mag and Run.skill("twin_aces")) or (passives.still >= 1. and Run.skill("still_life")) or (passives.shadow > 0 and Run.skill("ambush"))
	_fire_slow = 0.25
	# Gunshots are loud: henchmen nearby come to look.
	get_tree().call_group("npc", "heard_gunshot", global_position)
	var muzzle := muzzle_position()
	var muzzle_global := global_position + muzzle

	var path := shot_path(muzzle)
	var dir: Vector2 = path.direction
	var start_height: float = path.height
	var aim_dir := dir
	if trio.specialized():
		trio.attack(dir)
		if sprite.animation == "attack_" + facing:
			sprite.stop()
			sprite.play("attack_" + facing)
	if trio.hero not in ["swarm", "hotwire"]:
		dir = dir.rotated(deg_to_rad(randf_range(-current_spread, current_spread)))
	bloom = minf(bloom + stats.bloom, stats.max_bloom)

	var rate: float = path.rate
	_spawn_bullet(dir, stats, shot_mult, muzzle_global, start_height, rate, sure_hit)
	var attack_power: float = stats.damage*Run.mult("dmg")*shot_mult*weapon_damage_mult()
	if sets.enabled: sets.fired(dir,attack_power)
	gold_fx.attack(dir,attack_power)
	if (passives.primed and Run.skill("showdown")) or (trio.combo >= 5 and Run.skill("multiball")):
		for offset in [-.14,.14]:
			_spawn_bullet(dir.rotated(offset),stats,shot_mult*.6,muzzle_global,start_height,rate,sure_hit)
	passives.primed = false
	passives.still = 0.
	if Run.has("double_tap") and randf() < Run.power("double_tap"):
		var extra := dir if trio.specialized() else aim_dir.rotated(deg_to_rad(randf_range(-current_spread, current_spread)))
		_spawn_bullet(extra, stats, shot_mult, muzzle_global, start_height, rate)
	if trio.specialized():
		return
	if ammo[w] <= 0:
		start_reload()
	var flash := MuzzleFlash.new()
	flash.color = aim_cone_color
	flash.size = stats.flash_size
	flash.position = muzzle
	flash.rotation = dir.angle()
	flash.z_index = -1 if facing in FLASH_BEHIND else 1
	add_child(flash)
	motion.attach_flash(flash,(muzzle-sprite.position)/(base_scale*motion.scale))

	if screen_shake and Settings.screen_shake:
		var cam := get_viewport().get_camera_2d()
		if cam != null and cam.has_method("shake"):
			cam.shake(stats.shake)

	if shell_casings:
		var shell := ShellCasing.new()
		# Pops out to the side of the gun (to his right), a little backward.
		var side := Vector2(-dir.y, dir.x)
		if side.y > 0.0:
			side = -side # always flick upward-ish so it's visible
		shell.velocity = side * randf_range(90.0, 150.0) - dir * randf_range(10.0, 40.0)
		shell.height = -muzzle.y * 0.85
		shell.height_speed = randf_range(200.0, 320.0)
		shell.length = stats.shell_length
		get_parent().add_child(shell)
		shell.global_position = global_position + Vector2(muzzle.x * 0.6, 0)


func _flow_rank(rank: int):
	sfx.flow_rank(rank)
	if rank!=6: return
	match Run.character:
		"protagonist":
			for w in ammo: ammo[w] = mag_size(w)
			reload_timer = 0.
		"swarm","highscore":
			trio.combat_roll(1.)
		"hotwire":
			trio.heat = 10
			trio.cooling = 2.*Run.mult("mag")
	# A perfect dodge can trigger Overdrive halfway through a dash.
	if dash_timer>0. and not _ghosting:
		_ghosting = true
		for n in get_tree().get_nodes_in_group("npc"):
			add_collision_exception_with(n)


func _flow_slash(before: Vector2):
	var reach := 105. if Run.character=="volt" else 70.
	for foe in get_tree().get_nodes_in_group("npc"):
		if _flow_hits.has(foe) or not passives._hostile(foe) or absf(foe.height-height)>40.: continue
		var foot := Geometry2D.get_closest_point_to_segment(foe.global_position,before,global_position)
		if ((foe.global_position-foot)*Vector2(1,2)).length()>reach: continue
		_flow_hits[foe] = true
		var hit_at: Vector2 = foe.global_position-Vector2(0,foe.height+85)
		flow_fx.strike(hit_at,dash_direction)
		foe.hit(36.*Run.mult("dmg"),hit_at,dash_direction,{"player":true,"kind":"flow_slash","dash":true})


func flow_landing(kind: String, origin := Vector2.INF, destination := Vector2.INF):
	if dead: return
	flow.finish(kind,origin,destination)
	if flow.drive<=0.: return
	terrain_attack()
	flow_fx.wave(global_position-Vector2.DOWN*height)
	for foe in get_tree().get_nodes_in_group("npc"):
		if not passives._hostile(foe) or absf(foe.height-height)>40.: continue
		var offset: Vector2 = foe.global_position-global_position
		if (offset*Vector2(1,2)).length()>flow_fx.RADIUS: continue
		foe.hit(28.*Run.mult("ability_dmg"),foe.global_position-Vector2(0,foe.height+60),
			offset.normalized(),{"player":true,"kind":"flow_wave"})


func start_dash(input_dir: Vector2, kind := "Dash") -> void:
	slide_left = 0.
	_dash_kind = kind
	_dash_origin = global_position
	_flow_hits.clear()
	flow.begin_dash()
	if sets.enabled: sets.dash()
	_dash_clear = global_position
	_dash_deck = on_piece
	sfx.cue("dash_" + Run.character,.06)
	Run.dashes += 1
	gold_fx.dash()
	passives.step_used = false
	# Dash the way you're pressing; if you're standing still, dash the way you face.
	if input_dir != Vector2.ZERO:
		dash_direction = input_dir.normalized()
	else:
		dash_direction = Vector2.RIGHT.rotated(DIRECTIONS.find(facing) * PI / 4.0)
	if Run.skill("rolling_draw"):
		passives.quickdraw = maxf(passives.quickdraw,2.)
	if Run.skill("fast_feed"):
		passives.load_rounds(2)
	if Run.skill("blade_rush"):
		passives.FX.crescent(self,dash_direction)
	if Run.skill("emergency_net"):
		trio.barrier = maxf(0,trio.barrier-1.)
	if Run.skill("pit_stop"):
		trio.cooling = 2.*Run.mult("mag")
	dash_timer = dash_time * (1.45 if terrain_kind=="ice" else 1.)
	if "frozen" in Run.mutation_perks: dash_timer *= 1.15
	if not in_light and sets.pair(11): dash_timer *= 1.15
	motion.dash_restart = true
	dash_charges -= 1
	if dash_charge_timer <= 0.0:
		dash_charge_timer = dash_cooldown_length()
	trail_timer = 0.0
	invulnerable = maxf(invulnerable, dash_time)
	_dash_hit.clear()
	_trail_drop = 0.0
	# orange Ascension: a charged dash starts Phantom Mode
	if Run.syn("orange", 4) and phantom_charge >= 1.0 and phantom_time <= 0.0:
		phantom_charge = 0.0
		phantom_time = 8.0
		_say("PHANTOM MODE", "orange")
	if phantom_time > 0.0:
		var ai = preload("res://scripts/effects/armed_afterimage.gd").new()
		if motion.illustration:
			ai.pose = motion.dash_ghost()
		else:
			ai.texture = sprite.sprite_frames.get_frame_texture(sprite.animation, sprite.frame)
			ai.flip = sprite.flip_h
			ai.sprite_offset = sprite.offset
		ai.sprite_scale = sprite.scale
		get_parent().add_child(ai)
		ai.global_position = global_position
	if Run.has("impact_dash") or phantom_time > 0.0 or flow.drive>0.:
		_ghosting = true
		for n in get_tree().get_nodes_in_group("npc"):
			add_collision_exception_with(n)
	if Run.has("combat_roll") and weapon() != "":
		if trio.specialized():
			trio.combat_roll(Run.power("combat_roll"))
		else:
			var w := weapon()
			ammo[w] = mini(mag_size(w), ammo[w] + maxi(1, floori(mag_size(w) * Run.power("combat_roll") + 0.00001)))
		reload_timer = 0.0


func _end_dash() -> void:
	dash_timer = 0.
	if not dead and _dash_kind!="" and global_position.distance_to(_dash_origin)>32.:
		flow.finish(_dash_kind)
	_dash_kind = ""
	_phase_damage = 0.0
	if _ghosting:
		_ghosting = false
		for n in get_tree().get_nodes_in_group("npc"):
			if n not in sets.ghosted: remove_collision_exception_with(n)


# Impact Dash: enemies he dashes through take a hit.
func _update_dash_hits() -> void:
	if sets.full(32): sets.charge_terrain()
	var discharge := Run.syn("orange", 3)
	# orange Major: the dash leaves a damaging trail
	if discharge:
		_trail_drop -= get_physics_process_delta_time()
		if _trail_drop <= 0.0:
			_trail_drop = 0.05
			var f = load("res://scripts/effects/damage_field.gd").new()
			f.radius = 45.0
			f.dps = 18.0 * Run.mult("dmg")
			f.duration = 2.0
			f.color = Color(1.0, 0.55, 0.15)
			f.info = {"player": true, "kind": "dash_trail", "dash": true}
			get_parent().add_child(f)
			f.global_position = global_position
	if not Run.has("impact_dash") and not discharge and _phase_damage <= 0.0:
		return
	for n in get_tree().get_nodes_in_group("npc"):
		if n.get("dead") == true or _dash_hit.has(n):
			continue
		if n.global_position.distance_to(global_position) < 70.0:
			_dash_hit.append(n)
			if Run.has("impact_dash"):
				n.hit(Run.power("impact_dash") * Run.mult("dmg"), n.global_position - Vector2(0, 100), dash_direction, {"player": true, "kind": "melee", "dash": true})
			if _phase_damage > 0.0:
				n.hit(_phase_damage, n.global_position - Vector2(0, 100), dash_direction, {"player": true, "ability": true, "kind": "ability", "source": "phase_dash", "dash": true})
			if n.has_method("stagger"):
				n.stagger(0.6 if discharge else 0.4, dash_direction * 260.0)
			if sets.enabled: sets.dashed(n)


func update_facing(input_dir: Vector2) -> void:
	var look := Vector2.ZERO
	var aiming := weapon() != "" and state != "sprint" and state != "dash"
	var using_mouse := false
	if grind_direction!=Vector2.ZERO:
		look = grind_direction
	elif state=="slide":
		look = _slide_dir
	elif state == "dash":
		look = dash_direction
	elif aiming or face_mouse_when_unarmed:
		var lift := _vault_lift if state == "wall" else 0.
		look = aim_point() - (global_position + Vector2(0, -AIM_HEIGHT - height - lift))
		using_mouse = true
	else:
		look = input_dir
	if look.length() < 0.1:
		return # Nothing to look toward; keep the current facing.
	if using_mouse:
		# Don't flicker between two directions when the mouse sits right on the edge
		# between them: only turn once the mouse is clearly into the next direction.
		var current_angle := DIRECTIONS.find(facing) * PI / 4.0
		if absf(angle_difference(current_angle, look.angle())) < PI / 8.0 + 0.12:
			return
	# Split the circle into 8 slices and pick the slice the look direction falls in.
	var slice := wrapi(roundi(look.angle() / (PI / 4.0)), 0, 8)
	facing = DIRECTIONS[slice]


## Finds the animation for this action ("idle", "walk", ...) in the current facing.
## Returns [name, flipped], or an empty array if there's no art for it.
func find_animation(action: String) -> Array:
	var frames := sprite.sprite_frames
	if frames.has_animation(action + "_" + facing):
		return [action + "_" + facing, false]
	if mirror_missing_directions and MIRROR.has(facing):
		var opposite: String = action + "_" + MIRROR[facing]
		if frames.has_animation(opposite):
			return [opposite, true]
	return []


## Tries each action in order and returns the first one that has art.
func first_available(actions: Array) -> Array:
	for action in actions:
		var found := find_animation(action)
		if not found.is_empty():
			return found
	return find_animation("idle")


func update_animation(delta: float) -> void:
	var moving := velocity.length() > 10.0

	# Which art to show, best choice first. Missing art falls back to the next option.
	var wishlist: Array
	var variant := "_unarmed" if weapon() == "" else "_" + weapon()
	match state:
		"dash":
			wishlist = ["dash" + variant, "dash", "run", "walk"]
		"sprint":
			wishlist = ["run" + variant, "run", "walk"]
		"slide":
			wishlist = ["crouch","dash","walk"]
		"crouch":
			wishlist = ["crouch_walk", "crouch"] if moving else ["crouch"]
		_:
			if weapon() != "":
				var aim := "aim_" + weapon()
				wishlist = [aim + "_walk", aim] if moving else [aim]
			elif moving:
				wishlist = ["walk"]
			else:
				wishlist = ["idle"]
	if trio.attack_time > 0 and state not in ["dash","sprint","crouch","slide"] and weapon() != "":
		wishlist.push_front("attack_walk" if moving else "attack")
	var choice := first_available(wishlist)
	var anim: String = choice[0]
	sprite.flip_h = choice[1]

	# Steps play faster or slower to match how fast he's actually moving.
	if anim.begins_with("walk"):
		sprite.speed_scale = clampf(velocity.length() / walk_anim_match_speed, 0.3, 2.0)
	elif (anim.begins_with("aim_") or anim.begins_with("attack_")) and anim.contains("_walk_"):
		# Aiming one way while walking the other: play the steps in reverse so he backs up.
		var facing_vec := Vector2.RIGHT.rotated(DIRECTIONS.find(facing) * PI / 4.0)
		sprite.speed_scale = -1.0 if velocity.normalized().dot(facing_vec) < -0.3 else 1.0
	else:
		sprite.speed_scale = 1.0

	if sprite.animation != anim:
		# When turning mid-walk, keep the step timing so the legs don't restart.
		var same_kind := String(sprite.animation).rsplit("_", true, 1)[0] == anim.rsplit("_", true, 1)[0]
		if trio.visible and anim.contains("_walk_") and String(sprite.animation).contains("_walk_"):
			same_kind = true
		var frame := sprite.frame
		var progress := sprite.frame_progress
		sprite.play(anim)
		if same_kind:
			sprite.set_frame_and_progress(frame % sprite.sprite_frames.get_frame_count(anim), progress)

	motion.advance(self,delta)
	if regalia.active: regalia.follow(self,delta)
	var shake := Vector2.ZERO
	if shake_timer > 0.0:
		shake = Vector2(randf_range(-1.0, 1.0), randf_range(-0.5, 0.5)) * hit_shake_strength * (shake_timer / hit_shake_time)
	sprite.position = Vector2(0.0, -height - _vault_lift - _street_lift) + shake
	grind_skate.follow(sprite.position,grind_direction,delta)
	mastery_aura.position = sprite.position
	mastery_aura.modulate.a = sprite.modulate.a
	flow_fx.follow(self,delta)


func update_trail(delta: float) -> void:
	if not dash_trail or dash_timer <= 0.0:
		return
	trail_timer -= delta
	if trail_timer > 0.0:
		return
	trail_timer = 0.03
	var ghost := motion.dash_ghost()
	ghost.texture_filter = sprite.texture_filter
	ghost.modulate = Run.mastery.trail(Run.character,Run.mastery.worn(Run.character,Run.mastery.Slot.TRAIL),Time.get_ticks_msec()*.001)
	ghost.modulate.a *= .62
	get_parent().add_child(ghost)
	ghost.global_transform = motion.global_transform
	get_parent().move_child(ghost, get_index()) # draw behind the player
	var tween := ghost.create_tween()
	tween.tween_property(ghost, "modulate:a", 0.0, 0.25)
	tween.tween_callback(ghost.queue_free)


## Called by bullets, beams and blasts that hit him.
## info: what hit him - "kind" (bullet, beam, explosive, hazard, melee), "attacker", "bleed" /
## "poison" (damage per second it leaves), "knockback" (how hard it pushes him).
func hit(damage: float, point: Vector2, direction: Vector2, info := {}) -> void:
	if Run.training.active and (Run.training.cfg.god or Run.training.cfg.incoming==0): return
	if dead:
		return
	var kind: String = info.get("kind", "bullet")
	if (kind=="light" or info.has("spotlight_slow")) and light_immune():
		return
	var attacker_node = info.get("attacker")
	if is_instance_valid(attacker_node) and attacker_node.has_method("terrain_attack"):
		attacker_node.terrain_attack()
	if info.get("electric",false) and terrain_kind in ["water","slime","heat","clinic","flux"]:
		var street = get_tree().get_first_node_in_group("street_terrain")
		if street:
			street.reactions.react(street.at(global_position,height),"electric",street.reactions.begin(street.world_key(global_position),false))
	if invulnerable > 0.0:
		if dash_timer>0. and damage>0. and kind in ["bullet","melee","beam","explosive"] and not info.get("player",false):
			flow.dodge()
			sets.dodge()
		if dash_timer > 0.0 and kind == "bullet" and not info.get("player", false):
			passives.dodge(direction)
		return
	if (kind == "bullet" or kind == "beam" or kind == "explosive") and _dome_protects(info.get("attacker")):
		return                             # Hardlight Dome
	if (kind == "bullet" or kind == "beam") and (mirror_time > 0.0 or (aegis_time > 0.0 and randf() < 0.5)):
		_deflect(info.get("attacker"))
		return
	if kind == "bullet" and "mirror_universe" in Run.gold and randf() < .5:
		_deflect(info.get("attacker"),damage*3.)
		return
	if kind=="poison" and poison_immune(): return
	if damage>0. and "spectral" in Run.mutation_perks and randf()<.08:
		_say("PHASE","green")
		return
	if damage > 0 and trio.block():
		return
	var unmitigated := damage
	damage *= _incoming_mult(kind)
	if Run.archives.live: Run.archives.live.values.prevented += maxf(0.,unmitigated-damage)
	if Run.training.active: damage *= Run.training.cfg.incoming*.01
	if damage > 0:
		Run.hits_taken += 1
		Run.mastery.session.untouched = false
		flow.hurt()
		sets.wounded()
		trio.combo = trio.combo / 2 if Run.skill("save_state") else 0
	var source = info.get("attacker")
	var origin: String = info.get("source_name","")
	if is_instance_valid(source) and source.get("display_name"):
		origin = str(source.display_name)
	if origin.is_empty():
		origin = "Unknown"
	if Run.archives.live: Run.archives.live.identify(source,origin)
	if is_instance_valid(source) and source.get("buffs") != null and source.buffs.has("mutation"):
		damage *= 1.3
	if info.has("lab_slow"):
		_start_debuff("lab_slow", .8, info.lab_slow)
	if info.has("spotlight_slow"):
		_start_debuff("spotlight_slow", 1.5, info.spotlight_slow)
	if info.has("spectrum"):
		light_hit(info.spectrum, null, info.get("light_duration", 1.0), origin)
		if dead:
			return
	if info.get("bleed", 0.0) > 0.0:
		_add_status("bleed", info.bleed, 4.0, origin)
	if info.get("poison", 0.0) > 0.0:
		_add_status("poison", info.poison, 5.0, origin)
	var push: float = info.get("knockback", 0.0)
	if aegis_time <= 0.0 and push > 0.0 and direction != Vector2.ZERO:
		velocity += direction.normalized() * push * (1.8 if terrain_kind=="slime" else 1.)
	_since_hit = 0.0
	if Run.syn("blue", 2):
		_reactive_stacks.append(5.0)       # blue Advanced: 3% resistance per hit, 10 at most
		if _reactive_stacks.size() > 10:
			_reactive_stacks.pop_front()
	# shields soak it up first: the extra shield, then your own
	var soaked := reserves.absorb(damage)
	damage -= soaked
	if shield > 0.0 and damage > 0.0:
		var s2 := minf(shield, damage)
		shield -= s2
		var spill := damage - s2
		damage = reserves.on_damage(self, spill)
		if shield<=0.: sets.broken()
		if spill > damage:
			circuit_breaker_triggered.emit(spill - damage, origin)
		soaked += s2
	if soaked > 0.0:
		shield_absorbed.emit(soaked, origin)
		shield_flash = 1.0
		impacts.shield(self,point,direction,soaked,shield<=0. and overshield<=0.)
		_on_absorbed(soaked)
	if overheal > 0.0 and damage > 0.0:
		var o := minf(overheal, damage)
		if Run.archives.live: Run.archives.live.values.prevented += o
		overheal -= o
		damage -= o
	if damage > 0.0:
		_lose_health(damage, point, true, kind, source, origin)


# Health actually going down (after shields). Big = a real hit (red number, shake, flash).
signal health_lost(amount, kind, attacker)
signal damage_source_recorded(amount, kind, source_name)
signal shield_absorbed(amount, source_name)
signal circuit_breaker_triggered(amount, source_name)
signal kill_recorded(npc, info)
signal damage_recorded(amount)
signal zip_motion(progress: float, feet: Vector2)
signal elevator_motion(feet: Vector2)

func _lose_health(damage: float, point: Vector2, big: bool, kind: String, attacker = null, origin := "Unknown") -> void:
	if Run.training.active and (Run.training.cfg.god or Run.training.cfg.incoming==0): return
	var before := health
	health = maxf(health - damage, 0.0)
	if sets.stand>0.: health = 1.
	if health<before:
		Run.mastery.session.hp_loss = true
		Run.mastery.session.untouched = false
	if health < before and not big:
		Run.hits_taken += 1
		flow.hurt()
		sets.wounded()
		trio.combo = trio.combo / 2 if Run.skill("save_state") else 0
	if rebirth_time > 0.0:
		health = maxf(health, 1.0)        # green Ascension: can't die during Rebirth
	damage_source_recorded.emit(before - health, kind, origin)
	health_lost.emit(before - health, kind, attacker)
	sets.hit_health()
	if big:
		blink_timer = hit_blink_time
		shake_timer = hit_shake_time
		hurt_flash = 1.0
		if screen_shake and Settings.screen_shake:
			var cam := get_viewport().get_camera_2d()
			if cam != null and cam.has_method("shake"):
				cam.shake(3.0)
	var number := DamageNumber.take(DamageNumber) as DamageNumber
	number.amount = int(round(damage))
	number.color = Color(1.0, 0.3, 0.3) if big else Color(1.0, 0.55, 0.4)
	if not big:
		number.scale_up = 0.75
	get_parent().add_child(number)
	number.global_position = point + Vector2(0, -10)
	# Second Skin: a shield when you drop low
	if Run.has("second_skin") and before >= max_health * 0.3 and health < max_health * 0.3 and health > 0.0 \
			and not _round_flags.has("second_skin"):
		_round_flags["second_skin"] = true
		add_overshield(Run.power("second_skin"), 8.0)
		_say("SECOND SKIN", "blue")
	if Run.syn("green", 4) and immortal_reserve >= 1.0 and rebirth_time <= 0.0 and health < max_health * 0.25:
		_start_rebirth()
	if health <= 0.0:
		_fatal()


# Check for a workshop reset or Life Support before going down.
func _fatal() -> void:
	# A workshop fight must never reload the scene and erase an unsaved design.
	if get_meta("workshop_test", false):
		health = max_health
		invulnerable = 2.0
		_say("PLAYTEST RESET", "green")
		return
	if life_support_time > 0.0:
		life_support_time = 0.0
		preload("res://scripts/effects/cast_fx.gd").play(get_parent(), "revive", global_position)
		health = max_health * 0.15
		invulnerable = 1.0
		_say("LIFE SUPPORT", "green")
		return
	if not gold_fx.rewind() and not trio.revive() and not sets.fatal():
		_go_down()


## How much of a hit gets through, from chips and armor (1 = all of it).
func _incoming_mult(kind: String) -> float:
	var m := Run.mult("dmg_taken")
	if sets.pair(21) and velocity.length_squared()<25.: m *= .85
	if sets.cores.has(0): m *= .75
	if "military" in Run.mutation_perks: m *= .9
	if passives.lone and Run.skill("duel_guard"):
		m *= .8
	if trio.heat >= 5 and Run.skill("grounded"):
		m *= .85
	match kind:
		"bullet", "beam":
			m *= Run.mult("proj_taken")
		"explosive":
			m *= Run.mult("expl_taken")
	if kind in ["bullet", "explosive", "melee"]:
		m *= 100.0 / (100.0 + armor())
	m *= 1.0 - 0.03 * _reactive_stacks.size()
	return m


## Physical armor reduces bullet, explosive and melee damage.
func armor() -> float:
	return Run.add("armor")


## Damage over time and floor hazards (bleeding, poison, fire): goes straight to health.
func take_status_damage(amount: float, kind: String, origin := "Unknown") -> void:
	if Run.training.active: amount *= Run.training.cfg.incoming*.01
	if kind=="poison" and poison_immune(): return
	if "military" in Run.mutation_perks: amount *= .9
	if dead or invulnerable > 0.0:
		return
	if kind == "hazard":
		amount *= Run.mult("dmg_taken")
	_since_hit = 0.0
	_lose_health(amount, global_position + Vector2(randf_range(-20, 20), -height - 120), false, kind, null, origin)


func poison_immune() -> bool:
	return decontaminated>0. or "quarantine" in Run.mutation_perks


func _add_status(kind: String, dps: float, seconds: float, origin := "Unknown") -> void:
	if kind=="poison" and poison_immune(): return
	var old: Array = statuses.get(kind, [0.0, 0.0])
	# Credit the strongest active effect, with ties going to the latest hit.
	if not statuses.has(kind) or dps >= old[0]:
		_status_sources[kind] = origin
	statuses[kind] = [maxf(old[0], dps), maxf(old[1], seconds)]


# Mirror Field and Aegis Mode can reflect a shot.
func _deflect(attacker, reflected := 0.) -> void:
	_say("DEFLECTED", "blue")
	if attacker == null or not is_instance_valid(attacker):
		return
	var b := Bullet.take(Bullet) as Bullet
	b.direction = (attacker.global_position - global_position).normalized()
	b.speed = 2400.0
	b.damage = reflected if reflected > 0 else 20.0 * Run.mult("dmg")
	b.color = Color(0.4, 0.8, 1.0)
	var source := "mirror_field" if mirror_time>0. else "aegis_mode"
	b.info = {"player": true, "kind": "bullet", "source": "mirror_universe" if reflected>0. else source}
	b.exclude = [get_rid(), hitbox.get_rid(), feet_hitbox.get_rid()]
	b.height = 110.0
	get_parent().add_child(b)
	b.global_position = global_position - Vector2(0, 110.0 + height)


func _healing_rate() -> float:
	if get_meta("corporate_lock",false):
		return 0.
	return 0.5 if Run.drawback("black_heart") else 1.0


## Biological Overflow converts healing past full into bonus health.
func heal(amount: float) -> void:
	if sets.stand>0.: return
	if in_light and sets.pair(9): amount *= 1.15
	if dead or amount <= 0.0:
		return
	amount *= Run.mult("heal_recv") * _healing_rate()
	var room := max_health - health
	health = minf(max_health, health + amount)
	if Run.archives.live: Run.archives.live.values.healing += minf(room,amount)
	if amount>room: sets.overflow(amount-room)
	if amount > room and Run.syn("green", 3):
		overheal = minf(overheal + (amount - room), max_health * 0.5)
	# green Ascension: healing fills the Rebirth reserve
	if Run.syn("green", 4) and rebirth_time <= 0.0:
		immortal_reserve = minf(1.0, immortal_reserve + amount / (max_health * 0.75))


func add_overshield(amount: float, seconds: float) -> void:
	var previous := overshield
	reserves.add_timed(amount, seconds)
	if Run.archives.live: Run.archives.live.values.shields += maxf(0.,overshield-previous)


## Spawning, rewinds and stat changes bypass Symbiosis and Full Circuit.
func restore_shield(amount: float) -> void:
	var maximum := max_shield()
	if amount <= 0.0 or shield >= maximum:
		return
	var before := shield
	shield = minf(maximum, shield + amount)
	if Run.archives.live: Run.archives.live.values.shields += shield-before
	reserves.check_rearm(self)
	if Run.has("symbiosis") and not sets.converting:
		_symbiosis_charge += shield - before
		# Keep partial progress across hits and tolerate fractional regen ticks.
		var batches := floori((_symbiosis_charge + 0.000001) / 10.0)
		if batches > 0:
			_symbiosis_charge = maxf(0.0, _symbiosis_charge - 10.0 * batches)
			heal(Run.power("symbiosis") * batches)
	if shield >= maximum:
		if sets.full(22): sets.return_fire()
		reserves.on_refill(self)


## Called by a buff pickup when you walk over it. Returns the message to show, or "" if the
## buff isn't needed right now (then it stays on the ground).
func apply_buff(kind: String, _from_pickup := false) -> String:
	var t := Run.mult("buff_time")
	match kind:
		"health":
			if health >= max_health and not Run.syn("green", 3):
				return ""
			var before := health
			heal(heal_amount)
			return "+%d HEALTH" % int(round(maxf(health - before, 0.0) + 0.0))
		"speed":
			_start_buff("speed", speed_boost_time * t)
			return "SPEED BOOST"
		"gun":
			_start_buff("gun", rapid_fire_time * t)
			return "RAPID FIRE"
		"shield":
			add_overshield(shield_amount, shield_time * t)
			_start_buff("shield", shield_time * t)
			return "SHIELD +%d" % int(shield_amount)
		"cooldown":
			_start_buff("cooldown", cooldown_boost_time * t)
			dash_charge_timer = minf(dash_charge_timer, dash_cooldown_length())
			return "FAST COOLDOWN"
		"light":
			_start_buff("light", light_resist_time * t)
			return "LIGHT RESISTANCE"
	return ""


func has_buff(kind: String) -> bool:
	return buffs.has(kind)


## How much of a light's damage gets through (for light hazards: multiply their damage by this).
func light_damage_multiplier() -> float:
	return light_resist if has_buff("light") else 1.0


func _start_buff(kind: String, seconds: float) -> void:
	buffs[kind] = seconds          # picking the same buff up again starts its timer over
	buff_lengths[kind] = seconds


func _update_buffs(delta: float) -> void:
	for kind in buffs.keys():
		buffs[kind] -= delta
		if buffs[kind] <= 0.0:
			buffs.erase(kind)
			if kind == "shield":
				reserves.timed = 0.0
			# Addiction: coming down off a buff slows you for a moment
			if Run.drawback("addiction"):
				_start_debuff("slow", 4.0, 0.25)
				_say("WITHDRAWAL", "orange")
	for kind in debuffs.keys():
		debuffs[kind] -= delta
		if debuffs[kind] <= 0.0:
			debuffs.erase(kind)
			debuff_strength.erase(kind)


const LIGHT_COLORS := {
	"pink": Color(1.0, 0.35, 0.75), "red": Color(1.0, 0.25, 0.25), "orange": Color(1.0, 0.6, 0.2),
	"blue": Color(0.4, 0.75, 1.0), "purple": Color(0.8, 0.4, 1.0), "green": Color(0.4, 1.0, 0.45),
}


## Destination moves share _vaulting. Timed movement powers end on their own
## timers, so a cancelled trip or an instant teleport never leaves a grace period.
func light_immune() -> bool:
	if _vaulting or dash_timer>0. or slide_left>0. or thrust_time>0. or velocity_time>0.:
		return true
	var terrain := get_tree().get_first_node_in_group("street_terrain")
	return terrain!=null and terrain.ride!=Vector2.INF


## Called by scripts/light_effects.gd when he's standing in a coloured light.
func light_hit(colour: String, _light: Node, duration_scale := 1.0, origin := "Red light") -> Variant:
	if dead or light_immune():
		return null
	# how much of it gets through: light resistance chips, and full exposure makes it worse
	var resist := clampf(Run.add("light_res"), -1.0, 0.9)
	var strength := (1.0 - resist) * (overexposed_mult if overexposed else 1.0)
	if Run.syn("pink", 3):
		strength *= 0.5                # pink Major: harmful light is half as strong
	last_light_color = colour
	if "neon_god" in Run.gold:
		gold_fx.illuminate()
		return null
	# Spectrum Overdrive, Refraction, or a light he took over (Chromatic Override): only the good side
	var friendly: bool = _light != null and _light.has_method("is_friendly") and _light.is_friendly()
	if (sovereign_time > 0.0 or refraction_time > 0.0 or friendly) and colour != "pink":
		_inverted_light(colour, 4.0)
		return null
	if colour == "pink":
		Run.light_buffs += 1
		warded = true
		exposure = minf(100.0, exposure + 30.0 * strength)
		_say("LIGHT WARD", colour)
		return null
	# protection: the pink buff pickup and/or a pink light's ward (used up now)
	var m := light_damage_multiplier() * (light_ward if warded else 1.0) * strength
	warded = false
	var dur := Run.mult("light_debuff_time") * duration_scale
	match colour:
		"red":
			hit(light_damage * m, global_position + Vector2(0, -120), Vector2.ZERO, {"kind": "light", "source_name": origin})
		"orange":
			_start_debuff("slow", light_slow_time * dur, clampf(light_slow * m, 0.0, 0.8))
			_say("SLOWED", colour)
		"blue":
			_start_debuff("short_range", light_range_time * dur, clampf(light_range_cut * m, 0.0, 0.85))
			_say("SHORT RANGE", colour)
		"purple":
			_start_debuff("slow_dash", light_cooldown_time * dur, 1.0 + (light_cooldown_slow - 1.0) * m)
			_say("SLOW COOLDOWNS", colour)
		"green":
			if m <= light_holster_resist:
				_say("RESISTED", colour)
			elif weapon() != "":
				weapon_index = 0   # gun away
				reload_timer = 0.0
				_say("GUN KNOCKED AWAY", colour)
	# pink Advanced: the light also gives you its good side (it lingers longer with Major)
	if Run.syn("pink", 2):
		_inverted_light(colour, 8.0 if Run.syn("pink", 3) else 4.0)
	return null


# Beneficial light effects from friendly lamps, Refraction and pink synergies.
func _inverted_light(colour: String, seconds: float) -> void:
	Run.light_buffs += 1
	match colour:
		"red":
			_start_buff("gun", seconds)
		"orange":
			_start_buff("speed", seconds)
		"blue":
			add_overshield(20.0, seconds + 2.0)
		"purple":
			if abilities:
				abilities.reduce_all(2.0)
		"green":
			heal(10.0)


func _start_debuff(kind: String, seconds: float, strength: float) -> void:
	debuffs[kind] = seconds
	debuff_lengths[kind] = seconds
	debuff_strength[kind] = strength


func _say(text: String, colour: String) -> void:
	FloatText.show_at(get_parent(), global_position + Vector2(0, -height - 215), text, LIGHT_COLORS.get(colour, Color.WHITE), 20)


func _go_down() -> void:
	Run.mastery.session.active = false
	flow.reset()
	flow_fx.hide()
	hit_material.set_shader_parameter("flow",false)
	Run.mastery.save()
	dead = true
	mastery_aura.hide()
	velocity = Vector2.ZERO
	hitbox.get_child(0).set_deferred("disabled", true)
	feet_hitbox.get_child(0).set_deferred("disabled", true)
	sprite.speed_scale = 0.0
	var tween := create_tween()
	tween.tween_property(sprite, "modulate", Color(0.6, 0.1, 0.2, 0.55), 0.5)
	tween.tween_interval(restart_delay)
	var director := get_tree().get_first_node_in_group("run_director")
	if director and director.has_method("finish_defeat"):
		Run.damage_closed = true
		director.phase = director.Phase.LOST
		tween.tween_callback(director.finish_defeat)
	else:
		tween.tween_callback(Run.new_run)
		tween.tween_callback(get_tree().reload_current_scene)


## The red blink and shake after being hit (runs even while down so they finish).
func _update_hurt(delta: float) -> void:
	blink_timer = maxf(blink_timer - delta, 0.0)
	shake_timer = maxf(shake_timer - delta, 0.0)
	hurt_flash = maxf(hurt_flash - delta * 3.0, 0.0)
	hit_material.set_shader_parameter("flash_amount", hit_blink_strength*Settings.hit_flash*.01 if blink_timer > 0.0 else 0.0)


func _draw() -> void:
	if _rail_time>0. and on_piece!=null:
		var fade := smoothstep(0.,.19,_rail_time)
		var a := to_local(_rail_start)
		var b := to_local(_rail_end)
		var lift := Vector2.UP*23.
		for foot in [a,b]:
			draw_line(foot,foot+lift,Color(.05,.06,.12,fade),6.,true)
			draw_line(foot,foot+lift,Color(.65,.85,.98,fade),2.,true)
		draw_line(a+lift,b+lift,Color(.1,.82,1.,.26*fade),10.,true)
		draw_line(a+lift,b+lift,Color(.42,.97,1.,fade),3.,true)
		if on_piece.height>=50:
			draw_string_outline(ThemeDB.fallback_font,(a+b)*.5+Vector2(-85,-38),"CTRL  ↓  DROP",HORIZONTAL_ALIGNMENT_CENTER,170,16,4,Color.BLACK)
			draw_string(ThemeDB.fallback_font,(a+b)*.5+Vector2(-85,-38),"CTRL  ↓  DROP",HORIZONTAL_ALIGNMENT_CENTER,170,16,Color(.5,1.,1.,fade))
	# A soft oval shadow under his feet (on the ramp/platform when he's up on one).
	draw_set_transform(Vector2(0.0, -height), 0.0, Vector2(1.0, 0.4))
	draw_circle(Vector2.ZERO, 34.0, Color(0, 0, 0, 0.45))
	# reloading: a little bar over his head
	if reload_timer > 0.0:
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		var r := Rect2(Vector2(-36, -height - 228), Vector2(72, 7))
		draw_rect(r.grow(2), Color(0, 0, 0, 0.7))
		draw_rect(Rect2(r.position, Vector2(r.size.x * (1.0 - reload_timer / maxf(reload_length, 0.01)), r.size.y)), Color(1.0, 0.85, 0.4))


# ================================================================ the run: chips and new systems

## Re-works the stats chips change (max health, shield, magazines). first = when the level starts.
func _skills_changed(refunded: bool) -> void:
	# Preserve the health fraction so cycling a max-health node cannot heal.
	var fraction := health / max_health
	_apply_run_stats(false)
	health = fraction * max_health
	if refunded:
		trio.energy = minf(trio.energy,trio.capacity())
		passives.quickdraw = minf(passives.quickdraw,2.)
		passives.shadow = minf(passives.shadow,Run.passive_value("shadow_walker"))
		passives.primed = false
		for mark in passives.marks.values():
			if mark.weapon != "":
				mark.remaining = minf(3.,mark.remaining)
		if trio.hero == "hotwire":
			trio.cooling = minf(trio.cooling,2.*Run.mult("mag"))


func _apply_run_stats(first: bool) -> void:
	var old_max := max_health
	max_health = maxf(20.0, base_max_health * Run.mult("max_health") + Run.harvest_health + Run.clinic_health)
	if Run.growth_bonus: max_health = roundf(max_health*1.25)
	if first:
		health = max_health
		shield = max_shield()
		dash_charges = max_dash_charges()
	else:
		health = clampf(health + maxf(max_health - old_max, 0.0), minf(health, 1.0), max_health)
		shield = minf(shield, max_shield())
		dash_charges = mini(dash_charges, max_dash_charges())
	reserves.sync_chips(self)
	if not Run.has("symbiosis"):
		_symbiosis_charge = 0.0
	for w in ammo:
		ammo[w] = mini(ammo[w], mag_size(w))


func starting_shield(id: String) -> float:
	return base_shield + Run.CHARACTERS[id].get("shield_bonus", 0.0)


func max_shield() -> float:
	return 0.0 if Run.drawback("system_failure") else starting_shield(Run.character) * Run.mult("max_shield") * (2.0 if aegis_time > 0.0 else 1.0)


func max_dash_charges() -> int:
	return 1 + int(Run.add("dash_charges")) + int(Run.sky_bonus)


func dash_cooldown_length() -> float:
	return dash_cooldown * Run.mult("dash_cd") * (cooldown_boost if has_buff("cooldown") else 1.0) \
			* (debuff_strength["slow_dash"] if debuffs.has("slow_dash") else 1.0) * (0.1 if phantom_time > 0.0 else 1.0) / flow.RECHARGE[flow.rank]


func _magazine_shot(w: String) -> float:
	var first: bool = ammo[w] == mag_size(w) and not _opener_spent.has(w)
	if onslaught_time > 0.0 or storm_time > 0.0:
		_opener_spent[w] = true
	else:
		ammo[w] -= 1
		_opener_spent.erase(w)
	return 1.0 + Run.power("first_impression") if first else 1.0


func mag_size(w: String) -> int:
	var base := pistol_mag if w == "pistol" else rifle_mag
	return maxi(1, roundi(base * Run.mult("mag")))


func start_reload() -> void:
	if trio.specialized():
		return
	var w := weapon()
	if w == "" or reload_timer > 0.0 or ammo.get(w, 0) >= mag_size(w):
		return
	reload_length = (pistol_reload if w == "pistol" else rifle_reload) / Run.mult("reload") / (1.0 + surge_amt)
	reload_timer = reload_length
	sfx.cue("reload")


# One bullet, with the chips that change it (damage, crits, piercing, ricochet).
func _spawn_bullet(dir: Vector2, stats: Dictionary, shot_mult: float, from: Vector2, start_height: float, rate: float, sure_hit := false) -> void:
	var hit_info := {"player": true, "kind": "bullet", "weapon": weapon()}
	if Run.training.active:
		Run.training.add_shot(hit_info)
		if Run.training.cfg.trial==0: hit_info.practice_aim = aim_point()
	elif Run.archives.live: Run.archives.live.shot(hit_info)
	var dmg: float = stats.damage * Run.mult("dmg") * shot_mult * weapon_damage_mult()
	var crit_margin: float = randf() - (crit_chance + Run.add("crit") + flow.CRIT[flow.rank])
	if sets.enabled: crit_margin -= sets.crit_bonus()
	if not in_light and "blackout" in Run.mutation_perks: crit_margin -= .2
	var crit := sure_hit or crit_margin < (.15 if passives.lone and Run.skill("stalker") else 0.)
	if crit:
		dmg *= crit_multiplier * Run.mult("crit_dmg")
	hit_info.crit = crit
	hit_info.crit_margin = crit_margin
	if sets.full(15): hit_info.set_aim = aim_point()
	if sets.infusion: hit_info.infusion = sets.infusion
	if sets.ready_rail:
		sets.ready_rail = false
		var rail = sets.launch(global_position,height,dir,dmg*3.,7)
		rail.info.merge(hit_info)
		rail.height_rate = rate
		return
	if trio.hero == "hotwire":
		hit_info.clamp = true
		impacts.show_reward(Run.mastery.Slot.SHOT,global_position+dir*154.-Vector2.DOWN*(height+86.),dir,.18)
		trio.sweep(dir, dmg, hit_info)
		return
	var bullet := Bullet.take(Bullet) as Bullet
	bullet.color = aim_cone_color
	bullet.direction = dir
	bullet.speed = stats.bullet_speed
	bullet.storm = storm_time > 0.0
	bullet.max_distance = weapon_range()
	bullet.damage = dmg
	bullet.info = hit_info
	if Run.mastery.worn(Run.character,Run.mastery.Slot.SHOT): bullet.info.mastery_shot = Run.character
	bullet.light_target = preload("res://scripts/lamp_colors.gd").target_at(self,aim_point())
	if trio.hero == "swarm":
		bullet.info.stinger = true
		bullet.info.launch = trio.launch
		bullet.speed = 1900
		var city = get_tree().get_first_node_in_group("mutation_city")
		if not bullet.light_target and not (city and city.live and city.aim(aim_point()).is_finite()):
			bullet.seeking = trio.nearest(global_position, dir, bullet.max_distance)
	elif trio.hero == "highscore":
		bullet.info.pixel = true
	bullet.pierce = 99 if onslaught_time > 0.0 else 0
	if sets.infusion: bullet.color = Run.ChipDB.ink(sets.infusion)
	if sets.infusion=="orange": bullet.pierce = maxi(bullet.pierce,3)
	if (passives.quickdraw > 0 and weapon() == "pistol" and Run.skill("fan_fire")) or (aiming_down and Run.skill("long_shot")) or (passives.lone and Run.skill("last_stand")) or Run.skill("piercing_sting"):
		bullet.pierce += 1
	bullet.ricochet = Run.power("ricochet")
	bullet.exclude = [get_rid(), hitbox.get_rid(), feet_hitbox.get_rid()]
	bullet.height = start_height       # flies at gun height; what it hits is judged on the floor
	bullet.height_rate = rate
	get_parent().add_child(bullet)
	bullet.global_position = from


## Damage bonuses that depend on the moment (Momentum, in the dark / in the light).
func weapon_damage_mult() -> float:
	var m := (1.0 + Run.power("momentum") * _momentum) * (1.0 + surge_amt)
	m *= flow.POWER[flow.rank]
	if sets.enabled: m *= sets.weapon_power()
	if trio.hero == "highscore":
		m *= (1.0 + trio.bonus() * .01) * (1.35 if trio.boost == "DAMAGE" else 1.0)
	if not in_light:
		m *= 1.0 + Run.power("darkwalker")
	if Run.syn("green", 3) and overheal > 0.0:
		m *= 1.0 + 0.25 * clampf(overheal / (max_health * 0.5), 0.0, 1.0)   # green Major
	if onslaught_time > 0.0:
		m *= 1.25                                                          # red Ascension
	if aegis_time > 0.0:
		m *= 1.0 + minf(0.5, _aegis_absorbed / 200.0)                      # blue Ascension
	return m


# Movement speed from chips and buffs.
func _speed_mods(input_dir: Vector2) -> float:
	var m: float = Run.mult("move") * (1.15 if Run.sky_bonus else 1.) * flow.SPEED[flow.rank]
	if sets.enabled: m *= sets.speed()
	if (passives.lone and Run.skill("hunter")) or (trio.heat >= 5 and Run.skill("momentum")):
		m *= 1.15
	if trio.boost == "SPEED":
		m *= 1.35
	if has_buff("speed"):
		m *= speed_boost
	if Run.has("momentum_drive"):
		m *= 1.0 + minf(_move_time / 5.0, 1.0) * Run.power("momentum_drive")
	if not in_light:
		m *= 1.0 + Run.power("nightcrawler")
	if input_dir != Vector2.ZERO and Run.has("retreat"):
		var direction := input_dir.normalized()
		for n in get_tree().get_nodes_in_group("npc"):
			if n.get("dead") == true:
				continue
			var to: Vector2 = n.global_position - global_position
			var d := to.length()
			if d < 350.0 and direction.dot(to / maxf(d, 1.0)) < -0.5:
				m *= 1.0 + Run.power("retreat")
				break
	if weapon() == "rifle":
		m *= 0.92                      # the rifle is heavy
	if surge_time > 0.0:
		m *= 1.0 + surge_amt                # Adrenal Surge
	if velocity_time > 0.0:
		m *= 1.6                            # Velocity
	if thrust_time > 0.0:
		m *= 1.5                            # Thruster Pack
	if _fire_slow > 0.0 and phantom_time <= 0.0 and velocity_time <= 0.0 and not sets.pair(18):
		m *= 1.0 - Run.power("strafe") if Run.has("strafe") else 0.82
	if Run.syn("orange", 2):
		m *= 1.0 + 0.25 * _engine          # orange Advanced: Momentum Engine
	if phantom_time > 0.0:
		m *= 1.3                           # orange Ascension: Phantom Mode
	return m


# Everything the run adds that ticks over time: shields, regeneration, bleeding, light exposure...
func _update_run(delta: float, _crouching: bool) -> void:
	_since_hit += delta
	reserves.tick(self, delta)
	_update_synergies(delta)
	invulnerable = maxf(invulnerable - delta, 0.0)
	shield_flash = maxf(shield_flash - delta * 3.0, 0.0)
	_fire_slow = maxf(_fire_slow - delta, 0.0)
	queue_redraw()
	if velocity.length() > 40.0:
		_move_time += delta
	else:
		_move_time = 0.0
	if _momentum > 0:
		_momentum_timer -= delta
		if _momentum_timer <= 0.0:
			_momentum = 0
	# dash charges come back one at a time
	if dash_charges < max_dash_charges():
		dash_charge_timer -= delta
		if dash_charge_timer <= 0.0:
			dash_charges += 1
			dash_charge_timer = dash_cooldown_length() if dash_charges < max_dash_charges() else 0.0
	else:
		dash_charge_timer = 0.0
	dash_cooldown_timer = dash_charge_timer if dash_charges == 0 else 0.0
	# light exposure
	var protected := light_immune()
	# Preserve the previous contact for real leave-light triggers on landing.
	if protected:
		_lit_before_travel = _lit_before_travel or in_light
		in_light = false
	else:
		var was_lit := in_light or _lit_before_travel
		_lit_before_travel = false
		in_light = false
		for l in get_tree().get_nodes_in_group("light_fixture"):
			if l.is_lit() and l.covers(global_position, height):
				in_light = true
				if sets.enabled: sets.light_entered(l,delta)
				break
		if was_lit and not in_light:
			if sets.enabled: sets.light_exit()
			reserves.leave_light(self)
	passives.tick(delta)
	trio.tick(delta)
	gold_fx.tick(delta)
	sprite.modulate.a = 0.35 if invisible else 1.0
	if in_light:
		exposure = minf(100.0, exposure + exposure_rate * Run.mult("exposure_gain") * delta)
	else:
		exposure = maxf(0.0, exposure - exposure_decay * delta)
	if exposure >= 100.0 and not overexposed:
		overexposed = true
		_say("OVEREXPOSED", "pink")
	elif exposure < 70.0:
		overexposed = false
	# your shield refills after a while without being hit
	var ms := max_shield()
	if shield < ms or (sets.full(29) and ms>0. and shield==ms and health<max_health):
		var rate := 0.0
		var delay := maxf(0.0, shield_delay - Run.power("jumpstart"))
		if _since_hit >= delay:
			rate = shield_regen * Run.mult("shield_regen")
		if Run.has("static_shield") and velocity.length() < 5.0:
			rate += Run.power("static_shield")
		if sets.pair(29): rate *= 1.1
		if sets.pair(22) and sets.active("near"): rate *= 1.2
		if shield>=ms:
			sets.converting = true
			heal(rate*delta*.5)
			sets.converting = false
		else: restore_shield(rate * delta)
	elif shield > ms:
		shield = ms
	if overheal > 0.0 and mutation_time <= 0.0:
		overheal = maxf(0.0, overheal - 3.0 * delta)
	# health regeneration
	var regen := Run.power("regenerator")
	if in_light:
		regen += Run.power("photosynthesis")
	if _since_hit > 6.0:
		regen += Run.power("pacemaker")
	if Run.syn("green", 2) and health < max_health * 0.3:
		regen *= 2.0                       # green Advanced
	if rebirth_time > 0.0:
		regen += max_health * 0.05         # green Ascension: Rebirth
	if regen>0. and sets.stand<=0.:
		if sets.pair(29): regen *= 1.1
		if in_light and sets.pair(9): regen *= 1.15
		var healed := regen * delta * _healing_rate()
		var excess := healed-(max_health-health)
		if Run.archives.live: Run.archives.live.values.healing += healed-maxf(0.,excess)
		health = minf(max_health,health+healed)
		if excess>0. and sets.enabled: sets.overflow(excess)
	# bleeding and poison
	_status_tick += delta
	if _status_tick >= 0.5:
		_status_tick -= 0.5
		for k in statuses.keys():
			var s: Array = statuses[k]
			take_status_damage(s[0] * 0.5, k, _status_sources.get(k,"Unknown"))
			s[1] -= 0.5
			if s[1] <= 0.0:
				statuses.erase(k)
				_status_sources.erase(k)


# ---------------------------------------------------------------- vaulting (Ctrl)

## Jump over a low wall right in front of him. Returns true if he vaults.
func _try_vault(input_dir: Vector2, automatic := false) -> bool:
	var dir := input_dir.normalized() if input_dir != Vector2.ZERO else facing_vector()
	var space := get_world_2d().direct_space_state
	var q := PhysicsRayQueryParameters2D.create(global_position, global_position + dir * (59. if automatic else 130.), 1, [get_rid()])
	var hit_res := space.intersect_ray(q)
	if hit_res.is_empty() or not (hit_res.collider as Node).is_in_group("vaultable"):
		return false
	var obstacle: Node = hit_res.collider
	if automatic and not obstacle.is_in_group("step_over"):
		return false
	if absf(height-float(obstacle.get_meta("floor_lift",0.)))>12.:
		return false
	var wall_d: float = global_position.distance_to(hit_res.position)
	var shape := CircleShape2D.new()
	shape.radius = 34.0
	for d in range(int(wall_d) + 40, 256 if automatic else 405, 10):
		var spot: Vector2 = global_position + dir * d
		var sq := PhysicsShapeQueryParameters2D.new()
		sq.shape = shape
		sq.transform = Transform2D(0.0, Vector2(1.0, 0.5), 0.0, spot)
		sq.collision_mask = collision_mask
		sq.exclude = [get_rid()]
		if not space.intersect_shape(sq, 1).is_empty():
			continue
		if Walkable.level_height(get_tree(),spot,on_piece)[1] != on_piece:
			continue
		# Sweep the feet past just this obstacle. Never skip a second wall.
		sq.exclude = [get_rid(),obstacle.get_rid()]
		sq.transform.origin = global_position
		sq.motion = spot-global_position
		if space.cast_motion(sq)[0] < .999:
			return false
		traverse_to(spot,on_piece,.17 if automatic else .32,42. if automatic else 98.,false,"Vault")
		return true
	return false


func traverse_to(spot: Vector2, deck: Node, duration: float, arc: float, impact := false, mode := "", anchor := Vector2.INF, far_anchor := Vector2.INF):
	if _vaulting or dead:
		return
	slide_left = 0.
	var rise: float = (deck.height_at(spot) if deck else 0.)-height
	var start := global_position
	_vaulting = true
	velocity = Vector2.ZERO
	state = "dash" if mode in ["Grind","Jump pad","Zip line"] else "walk"
	if mode=="Wall run":
		state = "wall"
		_wall_origin = anchor
		_wall_slope = (far_anchor.y-anchor.y)/(far_anchor.x-anchor.x)
		_wall_inward = 1. if start.y>anchor.y+(start.x-anchor.x)*_wall_slope else -1.
	_street_lift = 0.
	if mode=="Grind":
		grind_direction = (anchor if anchor!=Vector2.INF else start).direction_to(spot-Vector2.DOWN*rise)
	if mode!="":
		dash_direction = start.direction_to(spot)
		update_facing(dash_direction)
	collision_mask = 0
	z_index = 2
	var tw := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	tw.tween_method(func(k: float):
		global_position = start.lerp(spot,k)
		_vault_lift = sin(k*PI)*arc+rise*k
		if mode in ["Elevator","Jump pad"]:
			# Step onto the launch surface before departure, even from
			# the edge of the use radius. The lift follows the same track.
			var base := anchor if anchor!=Vector2.INF else start
			var boarding := start.lerp(base,smoothstep(0.,.12,k))
			var t := maxf(0.,(k-.12)/.88)
			if mode=="Elevator":
				t = smoothstep(0.,1.,t)
				elevator_motion.emit(base.lerp(spot,t)-Vector2.DOWN*(height+rise*t))
			global_position = boarding.lerp(spot,t)
			_vault_lift = rise*t+sin(t*PI)*arc
			sprite.position.y = -height-_vault_lift
		elif mode=="Wall run":
			# Leap from the floor to the edge, stride on the vertical face,
			# then push back into the playable area at the far end.
			var t := clampf((k-.19)/.62,0.,1.)
			var mount := smoothstep(0.,.19,k)
			var leave := smoothstep(.81,1.,k)
			global_position = start.lerp(anchor.lerp(far_anchor,t),mount).lerp(spot,leave)
			_vault_lift = rise*t+arc*(mount-leave)+sin(PI*(mount+leave))*28.
			wall_direction = anchor.direction_to(far_anchor) if t>0. and t<1. else Vector2.ZERO
			wall_distance = anchor.distance_to(far_anchor)*t
			sprite.position.y = -height-_vault_lift
		elif mode=="Grind":
			var board := start.lerp(anchor,smoothstep(0.,.14,k)) if anchor!=Vector2.INF else start
			global_position = board.lerp(spot,k)
			_vault_lift = rise*k+arc*smoothstep(0.,.14,minf(k,1.-k))
		elif mode=="Zip line":
			# Reel in from anywhere inside the boarding radius, then brake
			# and lower the rider onto the destination deck.
			var zip_progress := lerpf(k,smoothstep(0.,1.,k),.4)
			var boarding := start.lerp(anchor,smoothstep(0.,.17,k)) if anchor!=Vector2.INF else start
			global_position = boarding.lerp(spot,zip_progress)
			_vault_lift = rise*zip_progress+arc*smoothstep(0.,.19,minf(k,1.-k))
			zip_motion.emit(zip_progress,global_position-Vector2(0,height+_vault_lift))
		queue_redraw(),0.,1.,duration/Pace.MOVEMENT)
	tw.tween_callback(func():
		grind_direction = Vector2.ZERO
		wall_direction = Vector2.ZERO
		if state=="wall": state = "idle"
		grind_skate.hide()
		_vaulting = false
		_vault_lift = 0.
		on_piece = deck if is_instance_valid(deck) else null
		_update_height()
		if mode not in ["","Elevator"]:
			flow_landing(mode,anchor,far_anchor if mode=="Wall run" else spot)
		if impact and rise<=-48. and not dead:
			_drop_impact())


func _drop_impact():
	terrain_attack()
	var tint := Color("78fff1")
	preload("res://scripts/effects/explosion.gd").blast(get_parent(),global_position-Vector2.DOWN*height,142.,0.,tint)
	for foe in get_tree().get_nodes_in_group("npc"):
		if foe.dead or absf(foe.height-height)>32.:
			continue
		var dist: Vector2 = foe.global_position-global_position
		if (dist*Vector2(1,2)).length()<=155.:
			foe.hit(14.,foe.global_position-Vector2(0,foe.height+60),dist.normalized(),{"player":true,"kind":"drop"})
			if foe.has_method("stagger"):
				foe.stagger(.2,dist.normalized()*170.)


# ---------------------------------------------------------------- called by enemies, lights and the round

## An enemy went down (from anything).
func on_kill(npc: Node, info: Dictionary) -> void:
	if Run.archives.live: Run.archives.live.killed(npc,info)
	Run.mastery.session.killed(npc,info,self)
	Run.kills += 1
	kill_recorded.emit(npc, info)
	var kill_bonus := 1.2 if sets.pair(3) else 1.
	if info.get("player", false):
		flow.kill()
	sets.killed(npc,info)
	if info.get("player", false):
		if info.get("environment",false):
			Run.environment_kills += 1
			flow.reaction_kill(info.get("chain",{}))
		passives.elimination()
		trio.killed(npc)
		gold_fx.killed(npc)
	# colour synergies
	if Run.syn("red", 2):
		_blood_rush = mini(_blood_rush + 1, 5)
		_blood_rush_timer = 5.0
	if onslaught_time > 0.0:
		onslaught_time = minf(onslaught_time + 0.5, 12.0)
	if Run.syn("green", 2):
		heal(max_health * 0.01 * kill_bonus)
	if rebirth_time > 0.0:
		heal(max_health * 0.05 * kill_bonus)
	if Run.syn("orange", 3) and info.get("dash", false) and dash_charges < max_dash_charges():
		dash_charges += 1
	if Run.syn("purple", 2) and info.get("ability", false) and abilities:
		abilities.reduce_all(1.0)
	if Run.syn("pink", 3) and npc.has_method("_in_light") and npc._in_light():
		# pink Major: a kill in the light leaves a healing light field
		var f = load("res://scripts/effects/damage_field.gd").new()
		f.radius = 110.0
		f.dps = 8.0
		f.duration = 5.0
		f.color = Color(1.0, 0.4, 0.85)
		f.heals_player = true
		get_parent().add_child(f)
		f.global_position = npc.global_position
	if Run.has("vampire"):
		heal(Run.power("vampire")*kill_bonus)
	if Run.has("momentum"):
		_momentum = mini(_momentum + 1, 5)
		_momentum_timer = 6.0
	if Run.has("kinetic_recovery") and dash_charges < max_dash_charges() and randf() < Run.power("kinetic_recovery"):
		dash_charges += 1
	if npc.get("is_elite") == true and Run.has("harvest"):
		var room := Run.ChipDB.harvest_cap(Run.copies("harvest")) - Run.harvest_health
		var gain := minf(room, Run.power("harvest"))
		if gain > 0:
			Run.harvest_health += gain
			_apply_run_stats(false)
			_say("HARVEST  +%d MAX HP" % gain, "green")


## One of his shots was a critical hit.
func on_crit(npc: Node = null) -> void:
	sfx.cue("critical_hit",.095)
	if Run.has("feedback_loop") and abilities:
		abilities.reduce_all(Run.power("feedback_loop"))
	if Run.has("transfusion") and randf() < 0.25:
		heal(Run.power("transfusion"))
	# red Major: crits fire an extra bullet at a nearby enemy; every 10th crit explodes
	if Run.syn("red", 3) and npc != null:
		_crit_count += 1
		var best: Node = null
		var best_d := 650.0
		for n in get_tree().get_nodes_in_group("npc"):
			if n != npc and n.get("dead") != true:
				var d: float = n.global_position.distance_to(npc.global_position)
				if d < best_d:
					best_d = d
					best = n
		if best:
			var b := Bullet.take(Bullet) as Bullet
			b.direction = (best.global_position - npc.global_position).normalized()
			b.speed = 2800.0
			b.max_distance = best_d + 80.0
			b.damage = 15.0 * Run.mult("dmg")
			b.color = Color(1.0, 0.3, 0.3)
			b.info = {"player": true, "kind": "cascade"}
			var ex: Array[RID] = [get_rid(), npc.get_rid(), npc.get_node("Hitbox").get_rid(), npc.get_node("FeetHitbox").get_rid()]
			b.exclude = ex
			b.height = 100.0
			get_parent().add_child(b)
			b.global_position = npc.global_position - Vector2(0, 100)
		if _crit_count % 10 == 0:
			Explosion.blast(get_parent(), npc.global_position, 160.0, 40.0 * Run.mult("dmg"), Color(1.0, 0.3, 0.25),
				{"player": true, "kind": "cascade", "stagger": 0.4, "knockback": 200.0})


## He shot out a light.
func on_light_destroyed(light: Node) -> void:
	if sets.enabled: sets.destroyed(light)
	if Run.has("blackout"):
		for l in get_tree().get_nodes_in_group("light_fixture"):
			if l != light and l.has_method("switch_off") and l.global_position.distance_to(light.global_position) < 500.0:
				l.switch_off(Run.power("blackout"))
		_say("BLACKOUT", "pink")


func on_round_start() -> void:
	flow.reset()
	impacts.reset()
	sets.begin_round()
	_round_flags.clear()
	passives.reset()
	trio.reset()
	if Run.skill("starter_cell"):
		restore_shield(20)


# ================================================================ colour synergies (scripts/run/synergies.gd)

func _update_synergies(delta: float) -> void:
	_update_augment_effects(delta)
	# timers
	if _blood_rush > 0:
		_blood_rush_timer -= delta
		if _blood_rush_timer <= 0.0:
			_blood_rush = 0
	onslaught_time = maxf(onslaught_time - delta, 0.0)
	phantom_time = maxf(phantom_time - delta, 0.0)
	rebirth_time = maxf(rebirth_time - delta, 0.0)
	sovereign_time = maxf(sovereign_time - delta, 0.0)
	if aegis_time > 0.0:
		aegis_time -= delta
		if aegis_time <= 0.0:
			_aegis_absorbed = 0.0
			shield = minf(shield, max_shield())
	for i in range(_reactive_stacks.size() - 1, -1, -1):
		_reactive_stacks[i] -= delta
		if _reactive_stacks[i] <= 0.0:
			_reactive_stacks.remove_at(i)
	# orange Advanced: momentum builds while you keep moving, fades when you stop
	var moving := velocity.length() > 40.0
	if Run.syn("orange", 2):
		_engine = clampf(_engine + (delta / 4.0 if moving else -delta / 3.0), 0.0, 1.0)
	# orange Ascension: moving charges Phantom Mode
	if Run.syn("orange", 4) and phantom_time <= 0.0 and phantom_charge < 1.0:
		phantom_charge = minf(1.0, phantom_charge + velocity.length() * delta / 6000.0)
		if phantom_charge >= 1.0:
			_say("PHANTOM READY - DASH", "orange")
	# pink Ascension: standing in light charges Spectrum Overdrive
	if Run.syn("pink", 4) and sovereign_time <= 0.0 and sovereign_charge < 1.0 and in_light and not light_immune():
		sovereign_charge = minf(1.0, sovereign_charge + delta / 8.0)
		if sovereign_charge >= 1.0:
			_say("SPECTRUM OVERDRIVE READY - G", "pink")
	if Input.is_action_just_pressed("overdrive"):
		if sovereign_charge >= 1.0:
			_start_sovereign()
		if abilities:
			abilities.try_overdrive()


# blue Major / Ascension: damage your shield soaked up
func _on_absorbed(amount: float) -> void:
	sets.absorb(amount)
	if Run.syn("blue", 3):
		reservoir += amount
		if reservoir >= 100.0:
			reservoir = 0.0
			Explosion.blast(get_parent(), global_position, 220.0, starting_shield(Run.character) * Run.mult("max_shield") * 0.6, Color(0.3, 0.7, 1.0),
				{"player": true, "kind": "energy_release", "stagger": 0.8, "knockback": 340.0})
			_say("ENERGY RELEASE", "blue")
	if Run.syn("blue", 4):
		if aegis_time > 0.0:
			_aegis_absorbed += amount
		else:
			aegis_charge = minf(1.0, aegis_charge + amount / 300.0)
			if aegis_charge >= 1.0:
				aegis_charge = 0.0
				aegis_time = 8.0
				shield = max_shield()          # (max shield is doubled now)
				_say("AEGIS MODE", "blue")


func _start_rebirth() -> void:
	immortal_reserve = 0.0
	rebirth_time = 8.0
	var previous := health
	health = minf(max_health, health + max_health * 0.4 * _healing_rate())
	if Run.archives.live: Run.archives.live.values.healing += health-previous
	statuses.clear()
	_say("REBIRTH", "green")


func _start_sovereign() -> void:
	sovereign_charge = 0.0
	sovereign_time = 8.0
	# all six colours' good sides at once
	for b in ["speed", "gun", "cooldown", "light"]:
		_start_buff(b, 8.0)
	add_overshield(40.0, 8.0)
	heal(max_health * 0.15)
	warded = true
	# nearby lights turn friendly; nearby enemies lose their light buffs and take more damage
	for l in get_tree().get_nodes_in_group("light_fixture"):
		if l.has_method("force_colour") and l.global_position.distance_to(global_position) < 750.0:
			l.force_colour("pink", 8.0)
	for n in get_tree().get_nodes_in_group("npc"):
		if n.get("dead") != true and n.global_position.distance_to(global_position) < 750.0:
			n.weak_timer = 8.0
			n.clear_light_buffs()
	_say("SPECTRUM OVERDRIVE", "pink")


## One of his bullets hit an enemy.
func on_weapon_hit(npc: Node, damage: float) -> void:
	if Run.syn("red", 4) and onslaught_time <= 0.0:
		onslaught += 1
		if onslaught >= 30:
			onslaught = 0
			onslaught_time = 6.0
			_say("ONSLAUGHT", "red")
	if sovereign_time > 0.0:
		var cols := [Color(1, 0.3, 0.8), Color(1, 0.25, 0.25), Color(1, 0.6, 0.2), Color(0.4, 1, 0.45), Color(0.3, 0.7, 1), Color(0.8, 0.4, 1)]
		Explosion.blast(get_parent(), npc.global_position, 70.0, 10.0 * Run.mult("dmg"), cols.pick_random(), {"player": true, "kind": "light"})


## Any damage he dealt (bullets, abilities, blasts).
func on_damage_dealt(damage: float) -> void:
	damage_recorded.emit(damage)
	if mutation_time > 0.0:
		overheal = minf(max_health * 0.4, overheal + damage * 0.15)   # Mutation tops up
	if rebirth_time > 0.0:
		heal(damage * 0.08)


# ================================================================ Neural Augment effects on him

func _update_augment_effects(delta: float) -> void:
	life_support_time = maxf(life_support_time - delta, 0.0)
	if thrust_time > 0.0:
		thrust_time = maxf(0, thrust_time - delta)
		if not _vaulting:
			_vault_lift = 92.0 + 4.0 * sin(Time.get_ticks_msec() / 80.0)
			# Test the actual feet against solids, including ignored flight obstacles.
			var q := PhysicsShapeQueryParameters2D.new()
			q.shape = $FeetCollision.shape
			q.transform = $FeetCollision.global_transform
			q.collision_mask = collision_mask
			q.exclude = [get_rid()]
			if get_world_2d().direct_space_state.intersect_shape(q, 1).is_empty():
				_thrust_clear = global_position
				_thrust_surface = on_piece
		if thrust_time <= 0.0:
			for b in _thrust_skips:
				if is_instance_valid(b):
					remove_collision_exception_with(b)
			_thrust_skips.clear()
			if not _vaulting:
				_vault_lift = 0.0
				global_position = _thrust_clear
				on_piece = _thrust_surface if is_instance_valid(_thrust_surface) else null
				_update_height()
				if _thrust_origin.distance_to(global_position)>48.:
					flow_landing("Thruster pack")
	refraction_time = maxf(refraction_time - delta, 0.0)
	mirror_time = maxf(mirror_time - delta, 0.0)
	surge_shield_time = maxf(surge_shield_time - delta, 0.0)
	storm_time = maxf(storm_time - delta, 0.0)
	if surge_time > 0.0:
		surge_time -= delta
		if surge_time <= 0.0:
			surge_amt = 0.0
	if mutation_time > 0.0:
		mutation_time -= delta
		if mutation_time <= 0.0:
			overheal = 0.0                 # the mutation wears off
	# Cellular Repair: health over time
	if _hot_left > 0.0:
		var h := minf(_hot_left, _hot_rate * delta)
		_hot_left -= h
		var previous := health
		health = minf(max_health, health + h * _healing_rate())
		if Run.archives.live: Run.archives.live.values.healing += health-previous
	# Shield Surge: refill even while being hit
	if surge_shield_time > 0.0 and shield < max_shield():
		restore_shield(shield_regen * Run.mult("shield_regen") * delta)
	# Velocity: a damaging trail while moving
	if velocity_time > 0.0:
		velocity_time -= delta
		if velocity_time<=0. and velocity_origin.distance_to(global_position)>48.:
			flow.finish("Velocity")
		_trail_drop -= delta
		if _trail_drop <= 0.0 and velocity.length() > 60.0:
			_trail_drop = 0.08
			var f = load("res://scripts/effects/damage_field.gd").new()
			f.radius = 45.0
			f.dps = 16.0 * Run.mult("ability_dmg") * flow.POWER[flow.rank]
			f.duration = 2.0
			f.color = Color(1.0, 0.55, 0.15)
			f.info = {"player": true, "ability": true, "kind": "ability", "source": "velocity"}
			get_parent().add_child(f)
			f.global_position = global_position
	# Deja Vu: remember where he was
	_hist_tick -= delta
	if _hist_tick <= 0.0:
		_hist_tick = 0.1
		var ammo_copy := ammo.duplicate()
		_history.append({"pos": global_position, "hp": health, "shield": shield, "over": reserves.timed,
			"stored": reserves.stored, "glow": reserves.afterglow, "ammo": ammo_copy, "kit": trio.snapshot()})
		if _history.size() > 51:
			_history.pop_front()


func add_hot(amount: float, seconds: float) -> void:
	_hot_left += amount * Run.mult("heal_recv")
	_hot_rate = _hot_left / maxf(seconds, 0.1)


# Hardlight Dome: is he inside a dome the shooter is outside of?
func _dome_protects(attacker) -> bool:
	for d in get_tree().get_nodes_in_group("hardlight_dome"):
		if d.contains(global_position):
			if attacker == null or not is_instance_valid(attacker) or not d.contains(attacker.global_position):
				return true
	return false


## City and boss rooms are physically disconnected. Never recall across them.
func reset_travel_history() -> void:
	slide_left = 0.
	if _dash_kind!="":
		_dash_kind = ""
		_end_dash()
	_history.clear()
	_hist_tick = 0.
	_thrust_clear = global_position
	_thrust_surface = on_piece
	if abilities:
		abilities.clear_beacon()


## Deja Vu: back to how things were `seconds` ago (place, health, shields, ammo - not cooldowns).
func rewind(seconds: float) -> void:
	var back := int(seconds / 0.1)
	if _history.is_empty():
		return
	var s: Dictionary = _history[maxi(0, _history.size() - 1 - back)]
	Explosion.blast(get_parent(), global_position, 70.0, 0.0, Color(0.8, 0.4, 1.0), {})
	if global_position.distance_to(s.pos)>32.: flow.finish("Deja vu")
	global_position = s.pos
	reset_physics_interpolation()
	preload("res://scripts/effects/cast_fx.gd").play(get_parent(), "deja_vu", global_position)
	on_piece = null
	_update_height()
	health = minf(s.hp, max_health)
	shield = minf(s.shield, max_shield())
	reserves.timed = s.over if reserves.timed_left > 0.0 else 0.0
	reserves.stored = s.stored
	reserves.afterglow = s.glow if reserves.glow_left > 0.0 else 0.0
	reserves.sync_chips(self)
	ammo = s.ammo.duplicate()
	trio.restore(s.get("kit", {}))
	for w in ammo:
		ammo[w] = mini(ammo[w], mag_size(w))
	reload_timer = 0.0
	statuses.clear()
	velocity = Vector2.ZERO
	Explosion.blast(get_parent(), global_position, 70.0, 0.0, Color(0.8, 0.4, 1.0), {})
	var cam := get_node_or_null("Camera2D") as Camera2D
	if cam:
		cam.reset_smoothing()
	_say("DEJA VU", "purple")


## Phase Dash: a long dash through enemies and bullets, hurting everyone crossed.
func phase_dash(eff: float) -> void:
	_dash_clear = global_position
	_dash_deck = on_piece
	var dir := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if dir == Vector2.ZERO:
		dir = (aim_point() + Vector2(0, 80.0 + height) - global_position).normalized()
	dash_charges += 1                      # doesn't use up a normal dash
	start_dash(dir,"Phase dash")
	dash_timer = dash_time * 1.6
	if not in_light and sets.pair(11): dash_timer *= 1.15
	if "frozen" in Run.mutation_perks: dash_timer *= 1.15
	invulnerable = maxf(invulnerable, dash_timer + 0.15)
	if not _ghosting:
		_ghosting = true
		for n in get_tree().get_nodes_in_group("npc"):
			add_collision_exception_with(n)
	_phase_damage = 30.0 * Run.mult("ability_dmg") * eff * flow.POWER[flow.rank]


var _phase_damage := 0.0


## Kinetic Slam: leap to a spot (it can be up on stairs or a landing) and slam down.
func slam_to(spot: Vector2, damage: float, radius: float, ab: Node, t := 0.5, lift := 140.0, deck: Node = null) -> void:
	if _vaulting:
		return
	slide_left = 0.
	var start := global_position
	# land on open ground, or on a walkable piece (stairs, landing)
	var space := get_world_2d().direct_space_state
	var shape := CircleShape2D.new()
	shape.radius = 30.0
	var dir := (spot - global_position)
	var target := global_position
	var landing := on_piece
	for k in range(10, -1, -1):
		var p: Vector2 = global_position + dir * (k / 10.0)
		var on_piece_there = Walkable.level_height(get_tree(), p, deck)[1]
		var sq := PhysicsShapeQueryParameters2D.new()
		sq.shape = shape
		sq.transform = Transform2D(0.0, Vector2(1.0, 0.5), 0.0, p)
		sq.collision_mask = 1 if on_piece_there != null else 1 | Walkable.GROUND_BLOCK_LAYER
		sq.exclude = [get_rid()]
		if space.intersect_shape(sq, 1).is_empty():
			target = p
			landing = on_piece_there
			break
	_vaulting = true
	velocity = Vector2.ZERO
	collision_mask = 0
	var tw := create_tween()
	t /= Pace.MOVEMENT
	tw.tween_property(self, "global_position", target, t).set_trans(Tween.TRANS_SINE)
	var rise: float = (landing.height_at(target) if landing != null else 0.0) - height
	tw.parallel().tween_method(func(k: float): _vault_lift = sin(k * PI) * lift + rise * k, 0.0, 1.0, t)
	tw.tween_callback(func():
		_vaulting = false
		_vault_lift = 0.0
		on_piece = landing if is_instance_valid(landing) else null
		_update_height()
		if start.distance_to(global_position)>32.:
			flow_landing("Kinetic slam" if ab else "Launchpad")
		if ab and is_instance_valid(ab):
			ab.slam_landed(global_position, damage, radius)
		var cam := get_viewport().get_camera_2d()
		if cam and cam.has_method("shake"):
			cam.shake(8.0))


## Thruster Pack: faster, and he flies over low walls and barriers for a while.
func start_thrust(seconds: float) -> void:
	if thrust_time <= 0:
		_thrust_origin = global_position
		slide_left = 0.
		_thrust_clear = global_position
		_thrust_surface = on_piece
	thrust_time = seconds
	for b in get_tree().get_nodes_in_group("vaultable"):
		if b is PhysicsBody2D and not _thrust_skips.has(b):
			add_collision_exception_with(b)
			_thrust_skips.append(b)
	_say("THRUSTERS", "orange")
