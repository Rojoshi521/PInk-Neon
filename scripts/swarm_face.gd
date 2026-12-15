extends RefCounted
## The train portrait uses solid angular eyes. Attach the same shapes to
## the head in each source pose, before mirroring and animation.
## Each anchor is the center of an eye in the original sheet.
const EYES := [
	[ [Vector2(151,84),Vector2(179,84)], [Vector2(458,81),Vector2(478,82)], [Vector2(733,82)] ],
	[ [Vector2(151,365),Vector2(178,365)], [Vector2(459,364),Vector2(479,365)], [Vector2(733,364)] ],
	[ [Vector2(151,644),Vector2(179,644)], [Vector2(459,642),Vector2(478,644)], [Vector2(734,643)] ],
	[ [Vector2(152,922),Vector2(177,922)], [Vector2(440,918),Vector2(460,920)], [Vector2(714,921)] ],
]
# Sample ink and cheek color from the same atlas so lighting, costumes,
# holograms and fading copies shade the eye geometry along with the face.
const INK := Vector2(152,84)

static func quads(row: int, view: int) -> Array:
	var parts := []
	if view>2: return parts
	var eyes: Array = EYES[row][view]
	for i in eyes.size():
		var at: Vector2 = eyes[i]
		var far := view==1 and i==1
		var scale := Vector2(-1. if i==1 else 1.,1.)
		if far: scale.x *= .46
		if view==2: scale.x *= .89
		var skin := at+Vector2(.5,7.5)
		# Base, slanted upper lid and square pupil. Leave the brows separate.
		for shape in [
			[skin, -9,-5, 8,-2, 8,6, -9,6],
			[INK, -9,-7, 9,-2, 8,1, -10,-3],
			[INK, -3,-4, 4,-2, 4,6, -3,6],
		]:
			if far and shape[0]==skin: continue
			var points := PackedVector2Array()
			for k in range(1,9,2):
				points.append(at+Vector2(shape[k],shape[k+1])*scale)
			parts.append([points,shape[0]])
	return parts
