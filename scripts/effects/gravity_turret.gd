extends Node2D

const SHEET := preload("res://art/gearhead/gearhead.png")
const FIELD := 365.0
const BLAST := 145.0
const FUSE := 3.0
const GOLD := Color("ffdd46")
const PINK := Color("ff377e")
var height := 0.0
var source: CharacterBody2D
var player: CharacterBody2D
var elapsed := 0.0


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	z_index = source.z_index


func _in_range(radius: float) -> bool:
	if not is_instance_valid(player) or player.dead or absf(player.height-height) > 32:
		return false
	if ((player.global_position-global_position)*Vector2(1,2)).length() > radius:
		return false
	var ray := PhysicsRayQueryParameters2D.create(global_position,player.global_position,17,
		[player.get_rid(),source.get_rid()])
	return get_world_2d().direct_space_state.intersect_ray(ray).is_empty()


func _physics_process(delta: float) -> void:
	if not is_instance_valid(source) or source.dead:
		queue_free()
		return
	var previous := elapsed
	elapsed += delta
	if previous < FUSE and elapsed >= FUSE:
		EnemyAudio.play(self,"gravity_blast")
		if _in_range(BLAST):
			player.hit(32*Run.enemy_damage_mult(),player.global_position-Vector2(0,85+height),
				player.global_position-global_position,{"kind":"explosive","attacker":source,"knockback":230.0})
	elif elapsed < FUSE and _in_range(FIELD) and player.dash_timer <= 0:
		var offset := global_position-player.global_position
		var step := offset.limit_length(135*delta)
		if not step.is_zero_approx() and player._can_step(step):
			player.move_and_collide(step)
			player._update_height()
	if elapsed >= FUSE+.42:
		queue_free()
	queue_redraw()


func _draw() -> void:
	var origin := Vector2(0,-height)
	draw_set_transform(origin,0,Vector2(1,.5))
	var k := elapsed/FUSE
	if k >= 1:
		var t := clampf((elapsed-FUSE)/.42,0,1)
		var r: float = BLAST*(1-pow(1-t,4))
		draw_circle(Vector2.ZERO,r,Color(GOLD,.8*(1-t)))
		draw_arc(Vector2.ZERO,r,0,TAU,64,Color(PINK,1-t),12,true)
		draw_set_transform(origin,0,Vector2.ONE)
		for i in 19:
			var dir := Vector2.from_angle(i*2.4)
			var point := dir*r*Vector2(1,.52)-Vector2.DOWN*(1+i%4)*sin(t*PI)*29
			draw_line(point,point-dir*24,Color(GOLD,1-t),5,true)
		return
	var pulse := .5+.5*sin(15*elapsed+k*k*21)
	var warning := GOLD.lerp(PINK,smoothstep(.5,.88,k))
	draw_circle(Vector2.ZERO,FIELD,Color(GOLD,.055))
	draw_arc(Vector2.ZERO,FIELD,0,TAU,88,Color(GOLD,.55),3,true)
	draw_circle(Vector2.ZERO,BLAST,Color(PINK,.16+.22*pulse))
	draw_arc(Vector2.ZERO,BLAST,0,TAU,64,PINK,5,true)
	draw_arc(Vector2.ZERO,BLAST+9,-PI/2,TAU*(1-k)-PI/2,64,Color.WHITE,5,true)
	for i in 24:
		var phase := fmod(elapsed*.85+i*.38197,1)
		var dir := Vector2.from_angle(i*2.4+elapsed*.65)
		var at := dir*lerpf(FIELD-20,50,phase)
		draw_line(at,at+dir.rotated(.47)*22,Color(warning,sin(phase*PI)),4,true)
		draw_line(at,at+dir.rotated(-.47)*22,Color(warning,sin(phase*PI)),4,true)
	draw_set_transform(origin,0,Vector2.ONE)
	draw_texture_rect_region(SHEET,Rect2(-54,-94,108,95),Rect2(1100,681,355,319))
	draw_circle(Vector2(0,-61),17+pulse*9,Color(warning,.42))
	draw_string(ThemeDB.fallback_font,Vector2(-40,-100),str(ceili(FUSE-elapsed)),HORIZONTAL_ALIGNMENT_CENTER,80,24,warning)
