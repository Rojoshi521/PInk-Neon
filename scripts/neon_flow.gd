extends RefCounted
## One chain per rider. Only completed moves open the next three-second window.
signal promoted(rank: int)
signal completed(kind: String, accepted: bool)

const WINDOW := 3.
const DECAY := .65
const LANDING := 1.
const DURATION := 8.
const GRADE := ["","D","C","B","A","S","S+"]
const TITLE := ["","WARM UP","IN MOTION","STREET RUNNER","HIGH VOLTAGE","NEON FLOW","OVERDRIVE"]
const THRESHOLD := [0,1,3,5,7,10,15]
const SPEED := [1.,1.05,1.10,1.15,1.20,1.25,1.25]
const POWER := [1.,1.,1.05,1.10,1.15,1.20,1.30]
const RECHARGE := [1.,1.,1.,1.10,1.20,1.25,1.50]
const CRIT := [0.,0.,0.,0.,0.,.10,.20]
const COLORS := [Color.WHITE,Color("fffaff"),Color("54f9ff"),Color("579bff"),Color("cd86ff"),Color("ff469e"),Color("fff596")]
const RIDER_EFFECT := {
	"protagonist":"Refill both magazines on activation.",
	"photographer":"Build Perfect Focus twice as fast.",
	"volt":"Dash slashes reach 50% farther.",
	"swarm":"Recall every deployed stinger on activation.",
	"hotwire":"Reach maximum Overclock heat on activation.",
	"highscore":"Restore all Pixel Blaster energy on activation."
}

var points := 0
var rank := 0
var grace := 0.
var decay_left := 0.
var drive := 0.
var landing := 0.
var notice := ""
var notice_time := 0.
var flash := 0.
var _last_action := ""
var _last_stop := Vector2.INF
var _dodged := false


func reset():
	points = 0
	rank = 0
	grace = 0.
	decay_left = 0.
	drive = 0.
	landing = 0.
	notice_time = 0.
	flash = 0.
	_last_action = ""
	_last_stop = Vector2.INF
	_dodged = false


func tick(delta: float, traveling: bool):
	notice_time = maxf(0.,notice_time-delta)
	flash = maxf(0.,flash-delta)
	landing = maxf(0.,landing-delta)
	if drive>0.:
		drive -= delta
		if drive<=0.: reset()
		return
	if points==0 or traveling: return
	if grace>0.:
		grace -= delta
		if grace>0.: return
		decay_left = grace
		grace = 0.
	else:
		decay_left -= delta
	while decay_left<=0. and points>0:
		decay_left += DECAY
		_change(-1)


func reaction_kill(chain: Dictionary):
	if not chain or not chain.credit or chain.flow or points<=0 or drive>0.: return
	chain.flow = true
	_change(1,"REACTION")


func _change(amount: int, label := ""):
	points = clampi(points+amount,0,THRESHOLD.back())
	if points==0:
		reset()
		return
	var old := rank
	while rank>0 and points<THRESHOLD[rank]: rank -= 1
	while rank<6 and points>=THRESHOLD[rank+1]: rank += 1
	if amount>0:
		grace = WINDOW
		notice = "%s  +%d" % [label.to_upper(),amount]
		notice_time = 1.2
	elif label!="":
		notice = label
		notice_time = .85
	if rank>old:
		flash = .36
		if rank==6:
			drive = DURATION
			landing = 0.
		promoted.emit(rank)


func hurt():
	if points>0 and drive<=0.:
		_change(-2,"HIT  -2")


func begin_dash():
	_dodged = false


func dodge():
	if not _dodged and drive<=0.:
		_dodged = true
		_change(2,"Perfect dodge")


func kill():
	if landing>0. and drive<=0.:
		landing = 0.
		_change(1,"Landing kill")


func can_chain(kind: String, destination := Vector2.INF) -> bool:
	if kind=="Elevator" or kind=="Subway": return false
	if _last_action!=kind: return true
	# Distinct walls, cables and rails can be chained. Boarding the same
	# route in reverse from anywhere in its use radius never refreshes Flow.
	return destination!=Vector2.INF and _last_stop!=Vector2.INF and not destination.is_equal_approx(_last_stop)


func finish(kind: String, origin := Vector2.INF, destination := Vector2.INF) -> bool:
	if kind=="Vent": kind = "Jump pad"
	if kind in ["Elevator","Subway"]: return false
	var eligible := can_chain(kind,destination)
	# Remember the actual trip even on a rejected reversal, so alternating
	# ends of a single cable cannot award every second ride.
	_last_action = kind
	_last_stop = origin
	completed.emit(kind,eligible)
	if drive>0. or not eligible: return false
	var aerial := kind in ["Wall run","Grind","Zip line","Jump pad","Drop","Vault","Kinetic slam","Thruster pack","Launchpad"]
	landing = LANDING if aerial else 0.
	var value := 2 if kind in ["Wall run","Grind","Zip line","Jump pad"] else 1
	_change(value,kind)
	return true
