extends RefCounted
## World-space half diagonals of a floor tile. Keep the 2:1 projection.
const W := 154.0
const H := W * .5


static func project(i: float, j: float) -> Vector2:
	return Vector2((i - j) * W, (i + j) * H)
