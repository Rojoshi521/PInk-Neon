extends RefCounted

const PERIOD := 5.0
const WARNING := 3.0
const LIVE := 4.25


static func warning(tile: Dictionary, clock: float) -> bool:
	if tile.kind!="shock" and not tile.get("wired",false): return false
	var phase := fmod(clock,PERIOD)
	return phase>=WARNING and phase<LIVE


# Only the layout is shared. Burning, charge and heat belong to a single visit.
static func create(key: Vector2i, kind: String, lift := 0.) -> Dictionary:
	return {"key":key,"kind":kind,"lift":lift,"axis":Vector2i.RIGHT,
		"heat":0.,"burn":0.,"spread":0.,"charge":0.}
