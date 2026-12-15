extends "res://scripts/illustrated_rider.gd"
## The four illustrated strikes advance independently of Short Circuit.
var swing := 0
var last_hit := -4.

func next_swing():
	swing = 1 if time-last_hit>=3. else swing%4+1
	last_hit = time

func pose() -> String:
	if c.dash_extension>.2: return "charge"
	if c.shot>0:
		if swing==4: return "seal"
		if swing==3: return "upper"
		return "rifle"
	if c.sprint: return "run"
	if c.cast_time>.025 or c.special>.025: return "seal"
	if c.low>.52 and c.stride<.1: return "crouch"
	if c.stride>.1: return "run"
	return "reference" if view()==1 else "idle"
