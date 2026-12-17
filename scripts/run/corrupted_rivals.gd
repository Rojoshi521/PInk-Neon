extends RefCounted
## A rival belongs to the regular wave. Its bounty survives optional district trips.
const FIRST := 8
const CHANCE := 15.
const SCRAP := 40
const LOCKOUT := 5
const Art = preload("res://scripts/run/rival_art.gd")
const Metro = preload("res://scripts/metro_ui.gd")
const INTRO := preload("res://scripts/run/rival_entrance.gd").DURATION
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
var intro: float:
	get: return active.warning if is_instance_valid(active) and not active.dead else 0.

func roll(round_number: int, chance: float) -> String:
	if round_number<FIRST or round_number-last_round<=LOCKOUT or round_number in Run.Difficulty.BOSS_ROUNDS:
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
	if d.exploration_enabled:
		rival.patrol = d.Patrol.new(d.order,d.alive.size())
	d.events.modify(rival)
	d.alive.append(rival)
	active = rival
	last_round = Run.round_num
	last_hero = id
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

func _panel(c: Control, box: Rect2, cut: float):
	var p := box.position
	var q := box.end
	var edge := PackedVector2Array([p+Vector2(cut,0),Vector2(q.x,p.y),q-Vector2(0,cut),
		q-Vector2(cut,0),Vector2(p.x,q.y),p+Vector2(0,cut)])
	c.draw_colored_polygon(edge,Color("150c20f8"))
	c.draw_polyline(edge+PackedVector2Array([edge[0]]),TINT,2.,true)


func draw(c: Control, font: Font, center: float):
	if not is_instance_valid(active) or active.dead: return
	var art: Art = active.costume
	var display := Metro.font()
	var title: String = active.display_name.to_upper()
	if intro>0.:
		var t := INTRO-intro
		var p := Vector2(center-365.,111.-20.*pow(1.-clampf(t/.26,0.,1.),3.))
		_panel(c,Rect2(p,Vector2(730,136)),18.)
		c.draw_rect(Rect2(p+Vector2(17,18),Vector2(100,100)),Color("42132b"))
		art.portrait(c,Rect2(p+Vector2(17,18),Vector2(100,100)))
		c.draw_string(display,p+Vector2(134,29),"/// RIVAL INVASION",0,-1,18,TINT)
		c.draw_string(display,p+Vector2(134,63),title,0,-1,30,Color("fff0dc"))
		c.draw_string(font,p+Vector2(134,89),Art.TITLES[art.id],0,-1,17,art.tint)
		c.draw_string(font,p+Vector2(134,115),Art.TIPS[art.id],0,-1,18,Color("ffebf3"))
		c.draw_string(font,p+Vector2(495,29),"%.1f s" % (ceilf(intro*10.)*.1),HORIZONTAL_ALIGNMENT_RIGHT,62,18,TINT)
		c.draw_line(p+Vector2(579,12),p+Vector2(579,124),Color("69324c"),2.)
		# Rivals frequently land outside the camera. Mirror the same entrance here.
		var zoom := lerpf(.17,.30,smoothstep(.64,1.48,t))
		if last_hero=="hotwire":
			zoom = lerpf(.155,.30,smoothstep(1.16,1.7,t))
		active.entrance.draw(c,p+Vector2(654,104),zoom,t)
		return
	var bar := Rect2(center-152,146,360,6)
	_panel(c,Rect2(center-224,110,448,54),10.)
	art.portrait(c,Rect2(center-215,115,44,44))
	c.draw_string(font,bar.position-Vector2(0,8),title,0,-1,18,Color("ffedf6"))
	if active.enraged:
		c.draw_string(display,bar.position-Vector2(0,8),"OVERLOAD",HORIZONTAL_ALIGNMENT_RIGHT,bar.size.x,16,TINT)
	c.draw_rect(bar,Color("482134"))
	var total: float = maxf(1.,active.max_health+active.max_shield())
	var hp := bar.size.x*clampf(active.health/total,0.,1.)
	var shield := bar.size.x*clampf(active.shield/total,0.,1.)
	c.draw_rect(Rect2(bar.position,Vector2(hp,6)),TINT)
	c.draw_rect(Rect2(bar.position+Vector2(hp,0),Vector2(minf(bar.size.x-hp,shield),6)),Art.ICE)
