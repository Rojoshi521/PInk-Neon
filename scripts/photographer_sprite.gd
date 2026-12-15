extends "res://scripts/illustrated_rider.gd"

var lenses: Array

func pose() -> String:
	if c.special>.025 and c.dash_extension<.2 and c.shot<=.24:
		return "camera"
	return super.pose()

func lens() -> Vector2:
	var p := panel("camera")
	var local: Vector2 = lenses[view()]-Vector2(p[2],p[4])
	return pivot()+(local*Vector2(c.side,1.)*(130./(p[4]-p[3]))).rotated(tilt())
