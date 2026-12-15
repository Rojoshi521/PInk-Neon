extends CanvasLayer
const Metro = preload("res://scripts/metro_ui.gd")
## "Pick 1 of 3" for Neural Augments or Equipment: the run's first augment and gadget, and a new
## augment every few rounds (cell_director.gd). The game pauses; click a card or press 1 / 2 / 3.
##
##   var p := OfferPicker.new()
##   p.kind = "augment"            # or "equipment"
##   p.choices = OfferPicker.roll("augment", 3, Run.augments)
##   p.picked.connect(func(id): ...)
##   add_child(p)

signal picked(id: String)

const AugDB = preload("res://scripts/run/augment_db.gd")
const EqDB = preload("res://scripts/run/equipment_db.gd")
const Card = preload("res://scripts/run/choice_card.gd")

var kind := "augment"
var choices: Array = []          # ids
var title := ""
var subtitle := ""
var _root: Control
var _cards: Array = []
var _t := 0.0


## Draw only from this rider's kit. Late swaps may have just one option.
static func roll(of_kind: String, n: int, skip: Array = [], replacing := false) -> Array:
	var ids: Array = AugDB.BY_RIDER[Run.character] if of_kind=="augment" else EqDB.STARTERS[Run.character]
	var pool := []
	for id in ids:
		if id in skip: continue
		if id in AugDB.NEEDS_ANOTHER and skip.size()<=int(replacing): continue
		pool.append(id)
	pool.shuffle()
	return pool.slice(0, n)


static func info(of_kind: String, id: String) -> Dictionary:
	return AugDB.get_aug(id) if of_kind == "augment" else EqDB.get_eq(id)


func _ready() -> void:
	layer = 22
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().paused = true
	if title == "":
		title = "CHOOSE A NEURAL AUGMENT" if kind == "augment" else "CHOOSE YOUR EQUIPMENT"
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.draw.connect(_draw_back)
	add_child(_root)
	var key: String = Run.SLOT_KEYS[4]
	if kind == "augment":
		key = Run.SLOT_KEYS[mini(Run.augments.size(), 3)]
	var n := choices.size()
	var view := _root.get_viewport_rect().size
	var cw := 408.0
	var ch := 610.0
	var gap := 36.0
	var total := n * cw + (n - 1) * gap
	for i in n:
		var card := Card.new()
		card.setup(i, kind, info(kind, choices[i]), key, Vector2(cw, ch))
		card.selected.connect(choose)
		card.position = Vector2(view.x / 2.0 - total / 2.0 + i * (cw + gap), view.y / 2.0 - ch / 2.0 + 40.0)
		_root.add_child(card)
		_cards.append(card)


func _process(delta: float) -> void:
	_t += delta
	_root.queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var k: int = event.physical_keycode - KEY_1
		if k >= 0 and k < _cards.size():
			choose(k)
			get_viewport().set_input_as_handled()


func choose(i: int) -> void:
	get_tree().paused = false
	MenuAudio.play(kind)
	picked.emit(choices[i])
	queue_free()


func _draw_back() -> void:
	var view := _root.get_viewport_rect().size
	_root.draw_rect(Rect2(Vector2.ZERO, view), Color(0.03, 0.0, 0.05, 0.92))
	var font := ThemeDB.fallback_font
	var w := Metro.font().get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 46).x
	var y := view.y / 2.0 - 389.0
	Metro.frame(_root,Rect2((view.x-w)*.5-68,y-58,w+136,77),12)
	Metro.stop(_root,Vector2((view.x-w)*.5-34,y-16),Metro.PINK,13)
	Metro.stop(_root,Vector2((view.x+w)*.5+34,y-16),Metro.ROUTE[1],13)
	_root.draw_string(Metro.font(), Vector2(view.x / 2.0 - w / 2.0, y), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 46, Color(1.0, 0.35, 0.8, 0.85 + 0.15 * sin(_t * 3.0)))
	var sub := subtitle
	if sub == "":
		if kind == "equipment":
			sub = "Press %s to use your gadget during the run." % Run.SLOT_KEYS[4]
		else:
			var held := []
			for id in Run.augments:
				held.append(AugDB.get_aug(id).get("name", id))
			sub = "Augments so far: " + (", ".join(held) if not held.is_empty() else "none")
	var w2 := font.get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
	_root.draw_string(font, Vector2(view.x / 2.0 - w2 / 2.0, y + 61), sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(1, 0.8, 0.9, 0.7))
