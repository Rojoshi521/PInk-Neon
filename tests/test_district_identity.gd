extends "res://tests/test_districts.gd"
## Reuse the actual gates, combat, rewards and return path. Inspect each
## event just before the parent test clears its district.
var tracks := {}
var tones := {}
var last_field: WeakRef
var last_drop: WeakRef


func _snap(label):
	var f = d.districts.field
	var id: String = f.id
	if last_field: assert(not last_field.get_ref(),"District did not unload")
	if last_drop: assert(not last_drop.get_ref(),"Loot leaked into the next district")
	last_field = weakref(f)
	var current = f.event
	assert(f.scenery.lights.size()==6 and f.scenery.towers.size()==12)
	assert(f.scenery.id==id and current.DATA.has(id))
	var track: AudioStreamWAV = f.ambience.sound(id)
	var cue: AudioStreamWAV = f.ambience.sound(id,true)
	assert(track.stereo and track.loop_mode==AudioStreamWAV.LOOP_FORWARD and track.get_length()==6.)
	assert(cue.loop_mode==AudioStreamWAV.LOOP_DISABLED)
	assert(not tracks.has(hash(track.data)) and not tones.has(hash(cue.data)))
	tracks[hash(track.data)] = id
	tones[hash(cue.data)] = id
	var peak := 0
	var stereo := false
	var samples := track.data
	for j in range(0,samples.size(),52):
		var left := samples.decode_s16(j)
		peak = maxi(peak,absi(left))
		if left!=samples.decode_s16(j+2): stereo = true
	assert(stereo and peak>1000 and peak<32000)
	var settings = root.get_node("Settings")
	settings.city_volume = 70
	f.ambience._process(.5)
	assert(f.ambience.bed.playing and f.ambience.level>.6)
	var pos: Vector2 = d.CellBuilder.tile_pos(4,4)
	var side: Vector2 = d.CellBuilder.tile_pos(1,4)
	var foe = d.alive.front() if d.alive else null
	var health: float = p.health
	var old_beat: int = f.beat
	f.set_process(false)
	d._relocate(f.to_global(pos))
	current.age = 0.
	if id=="zero":
		foe._cast("rebuild")
	if id=="club": f.beat = 8
	current.tick(f,.05,pos)
	var pins := []
	current.markers(f,pins)
	match id:
		"sakura":
			assert(pins.size()==1 and pins[0].kind=="hazard")
			current.tick(f,.84,pos)
			assert(f.cooldown<=0)
		"meat":
			assert(current.lane==4 and pins.size()==1)
			current.tick(f,1.,pos)
		"net":
			current.tick(f,.58,side)
			current.tick(f,.58,d.CellBuilder.tile_pos(6,5))
			assert(current.points.size()==3 and current.fired==0)
		"club":
			assert(current.fired==1 and not current.encore_paid)
		"growth":
			assert(pins.size()==1 and pins.front().kind=="supply")
		"sky":
			assert(f.cars.size()==6)
		"zero":
			assert(current.points.size()==4 and current.fired==0)
	if id!="sky":
		assert(current.message!="" and current.cue==1)
		f.ambience._process(.01)
		assert(f.ambience.signal_player.playing)
	f.queue_redraw()
	if preview:
		root.get_camera_2d().target_zoom = .8
		root.get_camera_2d().zoom = Vector2.ONE*.8
		root.get_camera_2d().reset_smoothing()
		await super._snap(label+"_event")
	match id:
		"sakura":
			p.invulnerable = 0.
			current.tick(f,.9,pos)
			assert(current.fired==1 and f.cooldown>0.)
			p.invulnerable = 9999.
			p.health = p.max_health*.25
			current.tick(f,.4,pos)
			assert(current.picked and p.health>p.max_health*.25)
		"meat","net":
			foe.global_position = f.to_global(pos)
			foe.height = 0.
			current.tick(f,1.,side)
			assert(current.fired==1 and foe.stagger_timer>0)
		"growth":
			var flower: Vector2 = current.points.front()
			current.tick(f,.1,flower)
			assert(current.relief==5.)
			foe.health -= 10.
			var hurt: float = foe.health
			f._process(.1)
			assert(foe.health==hurt)
			f._process(5.)
			assert(foe.health>hurt)
		"club":
			var scrap: int = run.scrap
			f.beat = 24
			current.tick(f,.1,pos)
			current.tick(f,.1,pos)
			assert(current.encore_paid and run.scrap==scrap+25)
			f.beat = old_beat
		"sky":
			d._relocate(f.to_global(f.target()))
			p.dash_charges = 0
			f._process(.01)
			assert(current.relief==4. and p.dash_charges==1 and f.cars.all(func(c): return not c.visible))
			if preview:
				f.queue_redraw()
				await super._snap(label+"_green_wave")
			current.tick(f,4.,pos)
			assert(current.relief==0. and f._car(0)==d.CellBuilder.tile_pos(-1,1))
			f.checkpoint = 0
		"zero":
			p.dash_charges = 0
			current.tick(f,1.7,pos)
			assert(current.fired==1 and p.dash_charges==1)
	p.health = health
	if id!="sky":
		var pickup = load("res://scenes/pickups/buff.tscn").instantiate()
		pickup.position = f.to_global(side)
		last_drop = weakref(pickup)
		d.get_parent().add_child.call_deferred(pickup)
	settings.city_volume = 0
	f.ambience._process(.5)
	assert(f.ambience.level==0.)
	f.set_process(true)
	print("Checked ",id," event and stereo audio, peak ",peak)
