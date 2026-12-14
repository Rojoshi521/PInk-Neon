extends RefCounted
## A rival belongs to the regular wave. Its bounty survives optional district trips.
const FIRST := 4
const CHANCE := 15.
const SCRAP := 40
const LOCKOUT := 2
const INTRO := 2.5
const TINT := Color("ff375c")
const PROFILES := {
	"protagonist":{"chip":"berserker","skills":["showdown","flash_draw"],"casts":["rupture","bullet_storm"],"tip":"Dodge the three-shot fan after a weapon swap."},
	"photographer":{"chip":"glass_cannon","skills":["deep_focus","triple_print"],"casts":["deathmark","execution"],"tip":"Break sight to reset focus before the marked shot."},
	"volt":{"chip":"black_heart","skills":["blade_rush","cross_cut"],"casts":["phase_dash","afterimage_aug"],"tip":"Sidestep the green slash and avoid the abandoned image."},
	"swarm":{"chip":"heavy_metal","skills":["foundress","guard_duty"],"casts":["hardlight_dome","contagion"],"tip":"Break Honeycomb with a light hit. Get inside the dome."},
	"hotwire":{"chip":"system_failure","skills":["jump_start","wide_arc"],"casts":["kinetic_slam","velocity"],"tip":"Keep moving out of the slam and fourth-swing pulse."},
	"highscore":{"chip":"berserker","skills":["multiball","continue_plus"],"casts":["ricochet_array","blink"],"tip":"Watch for bank shots. Save a burst for the second life."}
}

var active
var last_round := -100
var last_hero := ""
var bounty := ""
var intro := 0.

func roll(round_number: int, chance: float) -> String:
	if round_number<FIRST or round_number-last_round<=LOCKOUT or round_number in Run.Difficulty.BOSSES:
		return ""
	if randf()*100.>=chance: return ""
	var pool := PROFILES.keys()
	pool.erase(Run.character)
	pool.erase(last_hero)
	return pool.pick_random()

func spawn(d, id: String):
	if id=="" or is_instance_valid(active) or d.arena or d.districts.active!="": return
	var actor = d._player()
	var used := []
	for foe in d.alive: used.append(foe.global_position)
	var spot = d._spawn_spot(actor,d.get_world_2d().navigation_map,used)
	if spot==null: return
	var rival = preload("res://scenes/characters/net_echo.tscn").instantiate()
	rival.rival = PROFILES[id]
	rival.warning = INTRO
	rival.player = actor
	rival.respawn_time = 0.
	rival.is_elite = true
	rival.max_health = 160.*Run.enemy_health_mult()
	rival.configure(actor,0,d.get_parent(),id)
	rival.position = spot
	rival._see_player_at()
	d.get_parent().add_child(rival)
	d.events.modify(rival)
	d.alive.append(rival)
	active = rival
	last_round = Run.round_num
	last_hero = id
	intro = INTRO
	MenuAudio.play("chip_corrupted")

func defeated(foe):
	if not is_instance_valid(active) or foe!=active: return
	active = null
	if not foe.dead: return
	bounty = PROFILES[last_hero].chip
	MenuAudio.play("reward")

func reward_chip() -> String:
	if bounty=="": return ""
	if Run.can_take(bounty): return bounty
	var pool := Run.ChipDB.CHIPS.filter(func(c): return c.color=="corrupted" and Run.can_take(c.id))
	return "" if pool.is_empty() else pool.pick_random().id

func draw(c: Control, font: Font, center: float):
	if not is_instance_valid(active): return
	var label: String = active.display_name.to_upper()
	if intro>0.: label = "INCOMING   /   "+label
	elif active.enraged: label += "   /   OVERLOAD"
	var bar := Rect2(center-175,143,350,6)
	c.draw_rect(Rect2(center-198,109,396,46),Color(.035,.005,.06,.9))
	c.draw_rect(bar,Color("482134"))
	bar.size.x *= clampf((active.health+active.shield)/(active.max_health+active.max_shield()),0.,1.)
	c.draw_rect(bar,TINT)
	c.draw_string(font,Vector2(center-196,134),label,HORIZONTAL_ALIGNMENT_CENTER,392,17,Color("ffedf6"))
	if intro>0.:
		var tip: String = PROFILES[last_hero].tip
		var at := Vector2(center-350,178)
		c.draw_string_outline(font,at,tip,HORIZONTAL_ALIGNMENT_CENTER,700,17,5,Color.BLACK)
		c.draw_string(font,at,tip,HORIZONTAL_ALIGNMENT_CENTER,700,17,Color.WHITE)
