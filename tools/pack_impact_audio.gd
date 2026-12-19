extends SceneTree
## Offline synthesis. Each strike is a short pitched transient, filtered noise and
## an optional pair of resonances. No PCM generation happens during a fight.
const RATE := 24000
# length, falling pitch, body, noise, low-pass, resonance, ring, decay
const SOUNDS := {
	"human":[.105,245.,.42,.62,.55,95.,.10,6.],
	"mutant":[.15,340.,.38,.57,.39,512.,.19,5.],
	"machine":[.13,320.,.30,.61,.93,1590.,.29,5.],
	"boss":[.23,147.,.55,.5,.4,266.,.20,5.],
	"armor":[.16,444.,.19,.7,.96,2320.,.39,6.],
	"plate":[.33,226.,.40,.69,.88,1050.,.37,5.],
	"shield":[.19,636.,.39,.19,.28,1024.,.31,6.],
	"shatter":[.43,330.,.28,.61,.9,2840.,.34,6.],
	"crit":[.21,590.,.37,.77,.97,1810.,.29,6.],
	"weak":[.25,720.,.34,.56,.76,2125.,.35,5.],
	"kill_human":[.26,222.,.56,.58,.43,137.,.25,5.],
	"kill_mutant":[.29,370.,.40,.46,.32,386.,.29,5.],
	"kill_machine":[.31,350.,.32,.68,.77,1054.,.27,5.],
	"kill_boss":[.94,131.,.62,.68,.44,175.,.24,3.8],
	"slam":[.27,145.,.55,.62,.45,225.,.15,6.],
	"overkill":[.39,175.,.55,.65,.53,439.,.18,5.],
	"zap":[.155,789.,.30,.39,.67,1400.,.26,6.],
	"pixel":[.11,1310.,.27,.19,.4,660.,.28,5.],
	"clamp":[.20,201.,.48,.53,.76,810.,.28,5.],
	"glass":[.15,767.,.12,.59,.91,2660.,.24,6.],
	"sting":[.114,890.,.21,.43,.57,477.,.22,6.]
}

func _initialize():
	var bank := preload("res://scripts/player_audio_bank.gd").new()
	var random := RandomNumberGenerator.new()
	random.seed = 34581
	for id in SOUNDS:
		var spec: Array = SOUNDS[id]
		var bytes := PackedByteArray()
		var length := int(RATE * spec[0])
		bytes.resize(length*2)
		var phase := 0.
		var noise := 0.
		var ringing := 0.
		for i in length:
			var t := i/float(RATE)
			var x := i/float(length)
			var pitch: float = spec[1]*(.35+.65*exp(-18.*x))
			if id=="pixel": pitch = 1310. if x<.36 else 655.
			if id=="zap": pitch *= 1.+.47*sin(t*TAU*80.)
			phase += TAU*pitch/RATE
			noise = lerpf(noise,random.randf_range(-1.,1.),spec[4])
			var ring: float = spec[5]
			if id in ["crit","weak","kill_mutant","shield"]: ring *= 1.-.47*x
			if id in ["plate","shatter","kill_machine","glass"]: ring *= 1.+.13*floor(x*11.)
			ringing += TAU*ring/RATE
			var tone := sin(phase)
			if id=="pixel": tone = signf(tone)
			var body: float = tone*spec[2] + noise*spec[3]*(1.-x)
			body += (sin(ringing)+sin(ringing*1.435)*.5)*spec[6]*.7
			if id=="kill_boss": body += sin(t*TAU*50.)*.4*smoothstep(.05,.14,x)
			var env := minf(1.,t*1300.)*exp(-float(spec[7])*x)*(1.-smoothstep(.8,1.,x))
			bytes.encode_s16(i*2,roundi(23300.*tanh(body)*env))
		var clip := AudioStreamWAV.new()
		clip.format = AudioStreamWAV.FORMAT_16_BITS
		clip.mix_rate = RATE
		clip.data = bytes
		bank.clips[id] = clip
	print("Packed ",bank.clips.size()," impact sounds")
	quit(ResourceSaver.save(bank,"res://art/audio/impacts.res",ResourceSaver.FLAG_COMPRESS))
