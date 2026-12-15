extends RefCounted
## Live prestige state shared by the player and menu. The illustration owns all drawing.
const DB = preload("res://scripts/run/prestige_db.gd")
var form: String
var neon: Color
var ascent := false
var pulse := 0.

func _init(id: String):
	form = id
	neon = Color(DB.FORMS[id][2])
