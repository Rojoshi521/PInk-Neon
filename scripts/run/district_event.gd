extends RefCounted
## One local event clock for each visit. No city rolls or wave timers are consumed.
const CB = preload("res://scripts/map/cell_builder.gd")
const ISO := Vector2(1,.5)
const DANGER := Color("ff7651")
const SAFE := Color("74ffcc")
# Title, hazard, field guide entry.
const DATA := {
	"sakura":["Lantern Bloom","Lightning","Leave the marked circle before lightning strikes. Return to the blossom to recover 12% health."],
	"meat":["Pressure Purge","Steam grates","Leave the striped grate before it vents. Lure enemies into the steam to stagger them."],
	"net":["Traceback","Trace discharge","Three snapshots of your position discharge in sequence. Catch your echo in a trace to stun it."],
	"club":["Encore","Crossing lasers","Evade the lasers on beats 8 through 24 without a hit for 25 bonus Scrap."],
	"growth":["Night Bloom","Toxic pools","Reach the flowering pod to neutralize all pools and halt enemy regeneration for five seconds."],
	"sky":["Green Wave","Express traffic","The first checkpoint clears traffic for four seconds and restores a dash."],
	"zero":["Boundary Reset","Collapsing perimeter","Move off the striped outer tiles before the reset. Staying inside restores one dash."]
}
var age := -3.5
var cycle := 0
var points := []
var fired := 0
var picked := false
var relief := 0.
var message := ""
var encore_failed := false
var encore_paid := false
var lane := 1
var cue := 0
var pulse := 0.


func _dash(actor):
	actor.dash_charges = mini(actor.max_dash_charges(),actor.dash_charges+1)


func _next(delay: float):
	cycle += 1
	age = -delay
	points.clear()
	fired = 0
	picked = false
	message = ""


func _start():
	cue += 1
	pulse = .55


func _near(a: Vector2, b: Vector2, radius: float) -> bool:
	return ((a-b)/ISO).length()<=radius


func _stagger(field, point: Vector2, radius: float):
	for enemy in field.host.d.alive:
		var pos: Vector2 = field.to_local(enemy.global_position)
		var inside := absf(CB.tile_of(pos).x-lane)<=.55 if field.id=="meat" else _near(pos,point,radius)
		if inside and enemy.height<36 and enemy.has_method("stagger"):
			enemy.stagger(1.6)


func tick(field, delta: float, pos: Vector2):
	var player = field.actor
	pulse = maxf(0.,pulse-delta)
	relief = maxf(0.,relief-delta)
	age += delta
	if age<0:
		return
	match field.id:
		"sakura":
			if not points:
				var at := CB.tile_of(pos).clamp(Vector2.ONE,Vector2(7,7))
				points.append(CB.tile_pos(at.x,at.y))
				_start()
			if age<1.7:
				message = "Leave the lightning ring"
			elif not fired:
				fired = 1
				pulse = .48
				if _near(pos,points[0],215.):
					field._hit(14.)
			elif age>=2.1 and not picked:
				message = "Collect the blossom for 12% health"
				if _near(pos,points[0],136.) and player.health<player.max_health:
					player.heal(player.max_health*.12)
					picked = true
					message = "Blossom collected"
			if age>6.1: _next(3.)
		"meat":
			if not points:
				lane = clampi(roundi((CB.tile_of(pos).x-1.)/3.),0,2)*3+1
				points.append(CB.tile_pos(lane,4))
				_start()
			message = "Leave the striped grate" if age<1.8 else "Steam stuns enemies"
			if age>=1.8 and not fired:
				fired = 1
				pulse = .6
				_stagger(field,Vector2.ZERO,0.)
			if age>=1.8 and age<2.7 and absf(CB.tile_of(pos).x-lane)<=.55 and player.height<36:
				field._hit(12.)
			if age>=2.7: _next(3.3)
		"net":
			if points.size()<3 and age>=points.size()*.56:
				if not points: _start()
				points.append(pos)
			message = "Leave your traces behind to stun the echo"
			if fired<points.size() and age>=1.75+fired*.56:
				var spot: Vector2 = points[fired]
				_stagger(field,spot,172.)
				if player.height<36 and _near(pos,spot,172.): field._hit(11.)
				fired += 1
				pulse = .28
			if age>3.45: _next(4.)
		"club":
			if field.beat>=8 and field.beat<=24:
				if not fired:
					fired = 1
					_start()
				message = "Evade every laser through beat 24" if not encore_failed else "Streak broken"
				if field.beat==24 and not encore_paid and not encore_failed:
					encore_paid = true
					Run.scrap += 25
					pulse = 1.
			if encore_paid: message = "Perfect streak   +25 Scrap"
			elif field.beat>24: message = ""
		"growth":
			if not points:
				var at: Vector2 = [Vector2(6,5),Vector2(2,3),Vector2(5,2),Vector2(3,6)][cycle%4]
				points.append(CB.tile_pos(at.x,at.y))
				_start()
			message = "Collect the flower to halt enemy healing and clear pools"
			if not picked and _near(pos,points[0],158.):
				picked = true
				relief = 5.
				pulse = .8
			if picked:
				message = "Pools neutralized   /   Regeneration halted   %.1fs" % relief
				if relief<=0.: _next(4.)
			elif age>7.: _next(3.)
		"sky":
			if relief>0.8:
				message = "Traffic cleared   %.1fs" % relief
			elif picked:
				message = "Traffic returning" if age<4.85 else ""
		"zero":
			# Never cover the Architect's safe zone or force a second dodge
			# during an active attack.
			if not field.host.d.alive: return
			var boss = field.host.d.alive[0]
			if boss.action not in ["rebuild","stunned"]:
				if points: _next(1.)
				return
			if not points:
				for at in [Vector2(0,4),Vector2(4,0),Vector2(8,4),Vector2(4,8)]:
					points.append(CB.tile_pos(at.x,at.y))
				age = 0.
				_start()
			message = "Leave the perimeter to restore a dash"
			if age>=1.65 and not fired:
				fired = 1
				pulse = .45
				var offset := (CB.tile_of(pos)-Vector2(4,4)).abs()
				if maxf(offset.x,offset.y)>3.5:
					field._hit(16.)
				else:
					_dash(player)
			if age>2.1: _next(7.)


func green_wave(player):
	if picked: return
	picked = true
	age = 0.
	relief = 4.
	_dash(player)
	_start()
	message = "Traffic cleared   /   Dash restored"


func markers(field, out: Array):
	for i in points.size():
		if field.id=="net" and i<fired: continue
		var benefit: bool = field.id=="growth" or (field.id=="sakura" and age>=2.1)
		if benefit and picked: continue
		var data: Array = DATA[field.id]
		out.append({"kind":"supply" if benefit else "hazard","pos":field.to_global(points[i]),
			"lift":0.,"name":data[0] if benefit else data[1]})


func draw(field):
	if not points: return
	match field.id:
		"meat":
			_strip(field,lane,age>=1.8)
		"zero":
			for i in [0,8]:
				_strip(field,i,fired>0)
				_strip(field,i,fired>0,true)
		"net","sakura","growth":
			for i in points.size():
				var benefit: bool = field.id=="growth" or (field.id=="sakura" and age>=2.1)
				if benefit and picked: continue
				var charged: bool = i<fired and not benefit
				if charged and field.id=="net" and age>2.08+i*.56: continue
				var color: Color = SAFE if benefit else (Color.WHITE if charged else DANGER)
				var radius: float = 158. if field.id=="growth" else (172. if field.id=="net" else (136. if benefit else 215.))
				field.draw_set_transform(points[i],0,ISO)
				field.draw_circle(Vector2.ZERO,radius,Color(color,.45 if charged else .18))
				field.draw_arc(Vector2.ZERO,radius,0,TAU,56,color,5,true)
				if benefit:
					for j in 6:
						var v := Vector2.from_angle(age+j*PI/3.)
						field.draw_circle(v*50,25.,SAFE)
					field.draw_circle(Vector2.ZERO,30,Color.WHITE)
				elif not charged:
					var k := clampf((age-.56*i)/(1.75 if field.id=="net" else 1.7),0.,1.)
					field.draw_arc(Vector2.ZERO,radius-14,-PI/2,TAU*k-PI/2,56,Color.WHITE,7,true)
				field.draw_set_transform(Vector2.ZERO)


func _strip(field, index: int, hot: bool, cross := false):
	var center := CB.tile_pos(4,index) if cross else CB.tile_pos(index,4)
	var along := Vector2(154,77) if cross else Vector2(-154,77)
	var across := Vector2(-154,77) if cross else Vector2(154,77)
	var a := center-along*4.5
	var b := center+along*4.5
	var width := across*(.5 if cross or field.id=="zero" else .55)
	var color := Color.WHITE if hot else DANGER
	field.draw_colored_polygon([a-width,a+width,b+width,b-width],Color(color,.43 if hot else .19))
	for sign in [-1,1]:
		field.draw_line(a+width*sign,b+width*sign,color,6,true)
	for i in 30:
		var p := a.lerp(b,i/30.)
		field.draw_line(p-width,p+width+along*.26,Color(color,.6),5,true)
