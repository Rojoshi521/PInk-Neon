extends RefCounted
## Station props share city art, footprints and clipping. Only a registered
## gameplay world handles input. A picker thumbnail never owns a live shop.
const PREFIX := "city:station_"
const GROUP := "Special terrain"
# Display name, palette caption, width, footprint in tiles, summary
const ITEMS := {
	"microchips": ["Microchip Vending Machine", "Microchips", 256, Vector2(1.07,.64), "Buy one of three chips or reroll the selection."],
	"generator": ["Generator", "Generator", 264, Vector2(1.12,.63), "Choose darkness or an extra chip option next round."],
	"tuner": ["Light Tuner", "Light tuner", 224, Vector2(.92,.56), "Set the working lights on the next piece for one round."],
	"vault": ["Vault", "Vault", 276, Vector2(1.16,.74), "Hold the zone and defeat the guards to unlock a rare chip."],
	"beacon": ["Elite Beacon", "Elite beacon", 169, Vector2(.64,.58), "Summon a single elite for a rare chip."],
	"bounty": ["Bounty Board", "Bounty", 253, Vector2(1.13,.51), "Accept a challenge for next round. Win a rare chip."],
	"fence": ["Chip Fence", "Chip fence", 260, Vector2(1.12,.68), "Sell a chip or fuse two of the same color into a new one."],
	"rehab": ["Augment Rehab", "Rehab", 246, Vector2(1.04,.68), "Swap or upgrade one of your augments."],
	"workbench": ["Equipment Workbench", "Workbench", 232, Vector2(.98,.62), "Improve your equipped item up to level 3."],
	"slots": ["Slot Machine", "Slots", 174, Vector2(.70,.55), "Spend Scrap to spin for a random prize."],
}


# Rare run-only variant, outside the workshop's standard station pool.
const EXCHANGE := ["Gold Exchange","Gold Exchange",256,Vector2(1.07,.64),"Buy one legendary chip. Stock persists until you pay to reroll."]

static func info(id: String) -> Array:
	return EXCHANGE if id == "exchange" else ITEMS[id]


static func kind(what: String) -> String:
	return what.trim_prefix(PREFIX) if what.begins_with(PREFIX) else ""


static func prop(id: String, at: Vector2) -> Array:
	var data: Array = info(id)
	return [PREFIX + id, at.x, at.y, data[2], data[3], Vector2(.5,.86)]
