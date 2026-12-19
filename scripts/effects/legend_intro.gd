extends Node2D
## First menu visit after completing every rider. Never delay input.
const Metro = preload("res://scripts/metro_ui.gd")
const Flair = preload("res://scripts/effects/mastery_fx.gd")
var t := 0.

func _input(event: InputEvent):
	if event.is_pressed() and not event.is_echo(): queue_free()

func _process(dt: float):
	t += dt
	if t>3.1:
		queue_free()
		return
	modulate.a = 1.-smoothstep(2.28,3.1,t)
	queue_redraw()

func _draw():
	draw_rect(Rect2(0,0,1920,1080),Color("0b041ce9"))
	var u := smoothstep(.12,1.1,t)
	for i in 6:
		var hero: String = Run.mastery.SIGNATURE.keys()[i]
		var ink: Color = Run.CHARACTERS[hero].accent
		var k := smoothstep(.2+i*.1,.85+i*.1,t)
		var p := Vector2(960+(i-2.5)*167.*u,413-73*k)
		draw_line(p-Vector2(0,530),p,Color(ink,k*.15),41.)
		draw_arc(p,54,0.,TAU*k,50,Color(ink,k),4.)
		Flair.icon(self,hero,p,31.,Color(ink,k),TAU*k)
	for i in 40:
		var x := 315.+i*32.
		var tint := Color.from_hsv(fposmod(t*.23+i*.025,1.),.62,1.,u)
		draw_line(Vector2(x,653),Vector2(x+34.,653),tint,5.)
	var font := Metro.font()
	draw_string(font,Vector2(0,595),"NEON LEGEND",HORIZONTAL_ALIGNMENT_CENTER,1920,136,Color(Metro.WHITE,u))
	draw_string(font,Vector2(0,746),"SIX RIDERS   /   ALL MASTERY COMPLETE",HORIZONTAL_ALIGNMENT_CENTER,1920,35,Color(Metro.PINK,u))
