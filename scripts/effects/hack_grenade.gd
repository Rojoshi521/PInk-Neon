extends "res://scripts/effects/grenade.gd"
## Reuses enemy flight, enemy time scaling and interception. No blast damage or fire.
const PINK := Color("ff348b")
const CYAN := Color("59f9ff")
var duration := 4.0


static func icon(canvas: Node2D, at: Vector2) -> void:
	canvas.draw_circle(at,16,Color("180e26"))
	canvas.draw_arc(at,14,0,TAU,24,PINK,3,true)
	canvas.draw_rect(Rect2(at-Vector2(6,6),Vector2(12,12)),CYAN,false,2)
	canvas.draw_line(at+Vector2(-9,9),at+Vector2(9,-9),Color.WHITE,3,true)


func _explode() -> void:
	EnemyAudio.at(self,to,"hacker_emp")
	remove_from_group("enemy_grenade")
	_boom_t = 0.0
	var p = get_tree().get_first_node_in_group("player")
	if not p or p.dead or p.invulnerable > 0 or absf(p.height-to_height) >= 40:
		return
	var offset: Vector2 = (p.global_position-to)*Vector2(1,2)
	if offset.length() <= radius and not p._dome_protects(thrower):
		p.abilities.hack(duration)
		p._say("HACKED", "pink")


func _draw() -> void:
	var center := to - Vector2.DOWN * to_height
	if _boom_t >= 0:
		var k := _boom_t/.45
		_ellipse(center,radius,Color(PINK,.36*(1-k)),true)
		_ellipse(center,radius*sqrt(k),Color(CYAN,1-k),false,5)
		for i in 24:
			var pt := center + Vector2.from_angle(i*TAU/24)*Vector2(1,.5)*radius*k
			draw_rect(Rect2(pt,Vector2(12,5)),Color(Color.WHITE,1-k))
		return
	var t := _t/(flight_time+fuse)
	_ellipse(center,radius,Color(PINK,.09+.08*t),true)
	_ellipse(center,radius,Color("270d28"),false,5)
	_ellipse(center,radius,PINK,false,2.5)
	_ellipse(center,radius*(1-t),Color(CYAN,.85),false,1.5)
	for i in 16:
		var dir := Vector2.from_angle(TAU*i/16)*Vector2(1,.5)
		draw_line(center+dir*(radius-16),center+dir*radius,Color.WHITE,3,true)
	var font := ThemeDB.fallback_font
	var label := "HACK   %.1f" % (flight_time+fuse-_t)
	var pos := center+Vector2(-90,40)
	draw_string_outline(font,pos,label,HORIZONTAL_ALIGNMENT_CENTER,180,21,6,Color("170b23"))
	draw_string(font,pos,label,HORIZONTAL_ALIGNMENT_CENTER,180,21,Color.WHITE)
	var f := minf(1,_t/flight_time)
	var at := floor_position()-Vector2.DOWN*(lerpf(from_height,to_height,f)+arc_height*4*f*(1-f))
	draw_set_transform(at,_t*6,Vector2.ONE)
	icon(self,Vector2.ZERO)
