extends Node
## Separate from the score. City ambience volume controls the environment
## even when the player's music is muted.
const RATE := 12000
const NOTES := {"sakura":880.,"meat":118.,"net":660.,"club":247.,"growth":523.,"sky":392.,"zero":82.}
static var loops := {}
var bed := AudioStreamPlayer.new()
var signal_player := AudioStreamPlayer.new()
var level := 0.
var last_cue := 0
var field


func _ready():
	field = get_parent()
	add_child(bed)
	add_child(signal_player)
	if DisplayServer.get_name()=="headless":
		set_process(false)


func _process(delta: float):
	var target := Settings.city_volume*.01
	if field.actor.dead or field.host.resolving:
		target = 0.
	if not bed.stream and target>0:
		bed.stream = sound(field.id)
		signal_player.stream = sound(field.id,true)
		bed.volume_db = -80
		bed.play()
	level = move_toward(level,target,delta*2.)
	bed.volume_db = linear_to_db(maxf(.0001,level*.32))
	signal_player.volume_db = linear_to_db(maxf(.0001,level*.42))
	if field.event.cue!=last_cue:
		last_cue = field.event.cue
		if target>0: signal_player.play()


static func sound(id: String, cue := false) -> AudioStreamWAV:
	var key := id+("_cue" if cue else "")
	if loops.has(key): return loops[key]
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.stereo = true
	wav.loop_end = int(RATE*.65) if cue else RATE*6
	if not cue: wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	var bytes := PackedByteArray()
	bytes.resize(wav.loop_end*4)
	var random := RandomNumberGenerator.new()
	random.seed = hash(key)
	var low := 0.
	var soft := 0.
	var pan := 0.
	var hz: float = NOTES[id]
	for i in wav.loop_end:
		var t := i/float(RATE)
		var a := TAU*t
		var noise := random.randf_range(-1.,1.)
		low = lerpf(low,noise,.038)
		soft = lerpf(soft,noise,.32)
		var v := 0.
		var k := fmod(t,1.5)
		if cue:
			var u := fmod(t,.215)
			var pitch := hz*(1.+floorf(t/.215)*.25)
			v = .58*sin(TAU*pitch*u)*exp(-13.*u)*minf(1.,u*150.)
		else:
			match id:
				"sakura": # Wind chimes over a rain bed.
					var tone: float = [880.,1109.,1318.,987.][int(t/1.5)]
					v = .18*soft+.36*low+(.24*sin(TAU*tone*k)+.095*sin(TAU*tone*2.74*k))*exp(-3.2*k)*minf(1.,k*65.)
				"meat": # Compressor, piston strokes and relief valve.
					v = .14*sin(52*a+sin(13*a))+.09*sin(104*a)+.47*low
					v += (.4*sin(89*a)+.38*noise)*exp(-20*fmod(k,.75))+.34*soft*exp(-6*absf(k-1.13))
				"net": # Cooling fans and short packets of modem chatter.
					var word := fmod(k,.125)
					v = .34*low+.09*sin(126*a)+.05*sin(251*a)
					if k<.64:
						v += .18*sin(TAU*word*(740.+123.*floorf(k*8)))*sin(PI*word*8.)
				"club": # A muffled back room, bass through the wall, crowd swells.
					var kick := fmod(t,.5)
					v = .36*sin(310*kick+4.*(1.-exp(-57*kick)))*exp(-9*kick)
					v += (.72+.36*sin(a*.5))*low+.08*sin(a*147+1.7*sin(a))
				"growth": # Wet leaves, insects and descending drops.
					var chirp := fmod(k,.16)
					v = .52*low+.14*soft+.19*sin(2500*k+800*k*k)*exp(-12*k)
					if k>.88: v += .106*sin(2010*a+4.*sin(24*a))*sin(chirp*PI/.16)
				"sky": # Crosswind and a train sweeping past.
					var pass_by := exp(-pow(t-3.,2.)*1.9)
					v = (.63+.31*sin(a/3.))*low+.16*soft+pass_by*(.22*sin(a*(176.-4.*t))+.28*soft)
				"zero": # Beating substation hum with missing frames.
					v = (.19*sin(55*a)+.17*sin(56*a)+.06*sin(221*a))*(.7+.3*cos(a/3.))
					if k>.9 and k<1.1: v = .25*noise*exp(-18.*(k-.9))
		var fade := minf(1.,minf(i,wav.loop_end-1-i)/(RATE*.025))
		pan = .38*sin(a/6.) if id!="sky" else -.6*sin(a/6.+PI/2.)
		var sample := clampf(v*fade,-.84,.84)*26000.
		bytes.encode_s16(i*4,roundi(sample*(1.-pan)*.76))
		bytes.encode_s16(i*4+2,roundi(sample*(1.+pan)*.76))
	wav.data = bytes
	loops[key] = wav
	return wav
