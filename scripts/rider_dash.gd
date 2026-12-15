extends RefCounted
## Six keys per dash, evenly spaced from compression to heel strike.
## Body = hip height, lean in degrees, hand pull, hand lift.
## Each leg = knee forward, height, ankle forward, height. Last pair = toe angles.
const CLIPS := {
	# Gunslinger slides under fire, leading heel out and shoulders back.
	"protagonist": [
		[Vector4(52,10,-9,4),Vector4(36,39,22,11),Vector4(1,27,-35,14),Vector2(0,18)],
		[Vector4(49,6,-14,9),Vector4(41,46,37,22),Vector4(-12,27,-52,16),Vector2(-9,23)],
		[Vector4(46,-5,-9,12),Vector4(44,41,64,22),Vector4(-13,22,-51,31),Vector2(-22,32)],
		[Vector4(39,-13,2,10),Vector4(44,34,78,15),Vector4(-4,18,-45,26),Vector2(-24,24)],
		[Vector4(36,-10,6,6),Vector4(43,31,76,12),Vector4(5,17,-35,19),Vector2(-16,14)],
		[Vector4(43,3,1,3),Vector4(43,39,61,11),Vector4(13,24,-25,14),Vector2(-6,7)]],
	# Snapshot skips high with the camera braced against the chest.
	"photographer": [
		[Vector4(51,12,-8,3),Vector4(31,33,11,12),Vector4(3,29,-30,11),Vector2(4,9)],
		[Vector4(64,8,-14,7),Vector4(40,63,16,34),Vector4(-8,36,-42,16),Vector2(18,24)],
		[Vector4(83,-4,-18,12),Vector4(41,86,28,49),Vector4(-20,50,-55,51),Vector2(17,48)],
		[Vector4(88,-8,-16,15),Vector4(40,84,46,48),Vector4(-13,52,-49,67),Vector2(-6,60)],
		[Vector4(73,0,-12,10),Vector4(39,61,52,26),Vector4(0,39,-35,52),Vector2(-14,43)],
		[Vector4(55,11,-8,4),Vector4(36,43,36,11),Vector4(9,28,-28,23),Vector2(-3,17)]],
	# Ronin stretches into a low passing lunge.
	"volt": [
		[Vector4(48,16,-14,2),Vector4(36,35,25,11),Vector4(-6,25,-42,13),Vector2(0,12)],
		[Vector4(45,23,-19,5),Vector4(34,46,7,23),Vector4(-27,26,-65,15),Vector2(16,22)],
		[Vector4(49,29,-16,8),Vector4(34,49,11,24),Vector4(-36,37,-76,33),Vector2(20,30)],
		[Vector4(48,27,-5,6),Vector4(38,47,27,19),Vector4(-34,35,-74,36),Vector2(4,39)],
		[Vector4(42,20,7,2),Vector4(44,40,47,13),Vector4(-27,26,-65,22),Vector2(-9,24)],
		[Vector4(39,13,11,-3),Vector4(43,37,46,11),Vector4(-18,21,-54,14),Vector2(-3,13)]],
	# Swarm lifts both boots and trails them behind the thrust.
	"swarm": [
		[Vector4(56,9,-5,0),Vector4(30,36,18,11),Vector4(0,28,-34,12),Vector2(2,9)],
		[Vector4(70,15,-8,4),Vector4(24,48,-6,24),Vector4(-19,41,-56,31),Vector2(17,28)],
		[Vector4(80,21,-12,7),Vector4(14,52,-23,41),Vector4(-31,59,-69,62),Vector2(32,52)],
		[Vector4(81,18,-10,6),Vector4(20,53,-17,34),Vector4(-27,57,-64,68),Vector2(29,57)],
		[Vector4(74,7,-3,2),Vector4(33,53,20,23),Vector4(-12,43,-48,53),Vector2(9,40)],
		[Vector4(60,-3,4,1),Vector4(37,43,43,11),Vector4(5,30,-31,23),Vector2(-8,24)]],
	# Hotwire drives through the shoulder, then stamps down wide.
	"hotwire": [
		[Vector4(47,13,-9,-4),Vector4(37,32,25,11),Vector4(-5,23,-41,12),Vector2(0,12)],
		[Vector4(52,21,-14,1),Vector4(36,48,9,20),Vector4(-25,30,-61,14),Vector2(14,23)],
		[Vector4(63,25,-11,7),Vector4(44,68,27,36),Vector4(-30,41,-69,36),Vector2(15,38)],
		[Vector4(60,22,-5,8),Vector4(45,62,52,31),Vector4(-19,32,-58,46),Vector2(-6,51)],
		[Vector4(47,16,3,3),Vector4(44,48,61,15),Vector4(-9,22,-47,29),Vector2(-12,26)],
		[Vector4(37,9,7,-4),Vector4(44,36,49,11),Vector4(0,18,-39,11),Vector2(0,4)]],
	# Highscore kicks out of a tucked skate jump.
	"highscore": [
		[Vector4(50,6,-6,2),Vector4(32,36,17,11),Vector4(-3,25,-38,12),Vector2(0,9)],
		[Vector4(63,-5,-11,9),Vector4(43,61,37,28),Vector4(-17,38,-51,18),Vector2(-4,24)],
		[Vector4(76,-15,-4,14),Vector4(41,75,73,58),Vector4(-7,43,-41,63),Vector2(-28,59)],
		[Vector4(78,-11,5,11),Vector4(43,70,78,49),Vector4(10,52,-23,71),Vector2(-26,64)],
		[Vector4(65,2,9,6),Vector4(41,53,62,24),Vector4(16,38,-21,47),Vector2(-17,37)],
		[Vector4(49,12,4,1),Vector4(39,42,42,11),Vector4(7,26,-31,19),Vector2(-4,15)]],
}

var body: Vector4
var lead: Vector4
var rear: Vector4
var toes: Vector2

func sample(hero: String, progress: float) -> void:
	var keys: Array = CLIPS[hero]
	var frame := clampf(progress,0.,1.)*(keys.size()-1)
	var i := mini(floori(frame),keys.size()-2)
	var a: Array = keys[i]
	var b: Array = keys[i+1]
	var pre: Array = keys[maxi(0,i-1)]
	var post: Array = keys[mini(keys.size()-1,i+2)]
	body = a[0].cubic_interpolate(b[0],pre[0],post[0],frame-i)
	lead = a[1].cubic_interpolate(b[1],pre[1],post[1],frame-i)
	rear = a[2].cubic_interpolate(b[2],pre[2],post[2],frame-i)
	toes = a[3].cubic_interpolate(b[3],pre[3],post[3],frame-i)
