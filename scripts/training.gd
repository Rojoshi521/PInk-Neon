extends Node2D
const Metro = preload("res://scripts/metro_ui.gd")
const Gear = preload("res://scripts/run/equipment_db.gd")
const Augments = preload("res://scripts/run/augment_db.gd")
const CITY = preload("res://art/ui/metro/city.png")
const FLOOR := Rect2(48,332,1246,558)
var alternate: String
var previous_augments: Array
var previous_equipment: String
var leaving := false
var previous_form: String


func _enter_tree() -> void:
	# PlayerAbilities reads the loadout in its own _ready.
	previous_form = Run.prestige
	previous_augments = Run.augments
	previous_equipment = Run.equipment
	var kit: Array = Augments.BY_RIDER[Run.character]
	Run.augments = kit.slice(0,4)
	alternate = kit[4]
	Run.equipment = Gear.STARTERS[Run.character][0]
	Run.loadout_done = true


func _exit_tree() -> void:
	Run.prestige = previous_form
	Run.augments = previous_augments
	Run.equipment = previous_equipment
	Run.loadout_done = false
	# A reset can interrupt Time Fracture or the light color wheel.
	Run.enemy_time = 1.
	Engine.time_scale = 1.


func _ready() -> void:
	$Player.weapon_index = 1
	$Player/Camera2D.enabled = false
	$Camera2D.make_current()
	$Dummy.scored.connect($HUD/Breakdown.record)
	# Solid perimeter also bounds dashes and the Blink landing search.
	for side in [Vector2.UP,Vector2.RIGHT,Vector2.DOWN,Vector2.LEFT]:
		var wall := StaticBody2D.new()
		wall.add_to_group("zone_barrier")
		wall.position = FLOOR.get_center()+side*(FLOOR.size*.5+Vector2.ONE*200.)
		var collider := CollisionShape2D.new()
		var box := RectangleShape2D.new()
		box.size = Vector2(400,1500) if side.x else Vector2(2100,400)
		collider.shape = box
		wall.add_child(collider)
		add_child(wall)


func _unhandled_input(event: InputEvent) -> void:
	if leaving: return
	if event.is_action_pressed("ui_cancel"):
		leaving = true
		MenuAudio.play("back")
		get_tree().change_scene_to_file("res://scenes/main_menu.tscn")
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode==KEY_V:
		var menu := preload("res://scripts/run/prestige_menu.gd").new()
		menu.hero = Run.character
		menu.reward = true
		menu.practice = true
		menu.closed.connect(queue_redraw)
		add_child(menu)
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode==KEY_5:
		var outgoing: String = Run.augments[3]
		Run.equip_augment(3, alternate)
		alternate = outgoing
		$Player.abilities.sync_augments()
		MenuAudio.play("augment")
		queue_redraw()
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode==KEY_F:
		# Remove projectiles, companions, cooldowns and pending echo callbacks too.
		leaving = true
		MenuAudio.play("open")
		get_tree().reload_current_scene()


func _draw() -> void:
	var cyan: Color = Metro.ROUTE[1]
	draw_rect(Rect2(-4000,-4000,10000,9000),Color("0b0815"))
	draw_texture_rect_region(CITY,Rect2(0,0,1920,319),Rect2(0,213,1110,220))
	draw_rect(Rect2(0,0,1920,319),Color("07051577"))
	for x in range(0,1920,320):
		draw_rect(Rect2(x,0,15,319),Color("121628"))
		draw_rect(Rect2(x,0,4,319),Color("495268"))
		draw_rect(Rect2(x+4,195,4,93),Metro.PINK)
	for y in [10,291,315]:
		draw_rect(Rect2(0,y,1920,14),Color("292745"))
		draw_rect(Rect2(0,y,1920,3),Color("755477"))
	Metro.frame(self,Rect2(354,58,636,100),13)
	var font := Metro.font()
	draw_string(font,Vector2(375,102),"TRAINING  /  01",HORIZONTAL_ALIGNMENT_CENTER,594,35,Metro.PINK)
	var hero: Dictionary = Run.CHARACTERS[Run.character]
	draw_string(font,Vector2(375,139),hero.name.to_upper()+"  /  PRACTICE ONLY",HORIZONTAL_ALIGNMENT_CENTER,594,20,hero.accent.lightened(.3))
	var label := "TRY PRESTIGES" if Run.prestige=="" else "PRESTIGE  /  "+str(Run.PrestigeDB.FORMS[Run.prestige][0]).to_upper()
	Metro.frame(self,Rect2(354,174,636,69),10)
	draw_string(font,Vector2(375,219),"[V] "+label,HORIZONTAL_ALIGNMENT_CENTER,594,19,cyan)
	draw_rect(Rect2(0,330,1920,750),Color("101021"))
	draw_rect(FLOOR,Color("1b1c33"))
	for x in range(-1100,2400,160):
		for sign_x in [-1,1]:
			var a := Vector2(x,333)
			var b := a+Vector2(1112*sign_x,556)
			draw_line(a,b,Color("0d0c1d"),5)
			draw_line(a+Vector2.DOWN*2,b+Vector2.DOWN*2,Color("31314a"),1)
	draw_rect(FLOOR,Color("504867"),false,9)
	draw_rect(FLOOR.grow(-12),Color(cyan,.6),false,2)
	for x in range(78,1260,104):
		for y in [331,888]:
			draw_line(Vector2(x,y),Vector2(x+54,y),Metro.PINK,5)
	draw_set_transform($Dummy.position,0,Vector2(1,.5))
	for r in [115,225,335,445]:
		draw_arc(Vector2.ZERO,r,0,TAU,96,Color(cyan,.2),3,true)
		for i in 32:
			var axis := Vector2.RIGHT.rotated(i*TAU/32.)
			draw_line(axis*r,axis*(r-13),Color(cyan,.47),3)
	draw_set_transform(Vector2.ZERO,0)
	var hint := "[LMB] ATTACK   [1-4] AUGMENTS   [Q] %s   [TAB] LOADOUT" % Gear.get_eq(Run.equipment).name
	draw_string(font,Vector2(56,941),hint,HORIZONTAL_ALIGNMENT_CENTER,1230,19,Color("c1c3ef"))
	var swap: String = "[5] SWAP SLOT 4 FOR "+Augments.get_aug(alternate).name
	draw_string(font,Vector2(354,209),swap,HORIZONTAL_ALIGNMENT_CENTER,636,18,cyan)
