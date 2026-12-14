extends CanvasLayer
## Before each run:
##   1 - choose a character
##   2 - choose your first Neural Augment out of 3 random ones (key 1)
##   3 - choose your Equipment out of 3 random ones (Q)
## More augments come later in the run (cell_director.gd, every AUGMENT_EVERY rounds).

signal done

const OfferPicker = preload("res://scripts/run/offer_picker.gd")
const CharacterPicker = preload("res://scripts/run/character_picker.gd")


func _ready() -> void:
	layer = 25
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().paused = true
	_run.call_deferred()


func _run() -> void:
	if not Run.roster_confirmed:
		var picker := CharacterPicker.new()
		add_child(picker)
		Run.character = await picker.picked
	Run.augments = []
	var a := OfferPicker.new()
	a.kind = "augment"
	a.title = "CHOOSE YOUR FIRST NEURAL AUGMENT"
	a.subtitle = "Step 2 of 3   /   Press %s to use your first augment. You can add more during the run." % Run.SLOT_KEYS[0]
	a.choices = OfferPicker.roll("augment", 3)
	add_child(a)
	var aug: String = await a.picked
	get_tree().paused = true
	var e := OfferPicker.new()
	e.kind = "equipment"
	e.subtitle = "Step 3 of 3   /   Press %s to use this gadget during the run." % Run.SLOT_KEYS[4]
	e.choices = OfferPicker.roll("equipment", 3)
	add_child(e)
	var gear: String = await e.picked
	Run.augments = [aug]
	Run.equipment = gear
	Run.loadout_done = true
	get_tree().paused = false
	done.emit()
	queue_free()
