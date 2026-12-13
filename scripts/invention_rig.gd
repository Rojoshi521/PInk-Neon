extends AnimatedSprite2D

const ART = preload("res://art/inventor/machines.png")
const REGIONS := [Rect2(107,10,425,584),Rect2(633,171,568,385),Rect2(32,669,558,557),Rect2(694,612,463,619)]
var bot
var fall := 0.


func pose(actor,delta: float):
	bot = actor
	if bot.dead:
		fall = minf(1.,fall+delta/.6)
	queue_redraw()


func _draw():
	if bot == null:
		return
	var k: int = bot.model
	var t: float = bot.age
	var boot := smoothstep(0.,.5,t)
	var sign_x := -1. if bot.facing.contains("w") and k != 3 else 1.
	var pos: Vector2 = bot.sprite_origin*(1.-boot)-Vector2.DOWN*sin(PI*boot)*57.
	var region: Rect2 = REGIONS[k]
	var size: float = [.159,.165,.155,.19][k]
	var angle := fall*.8+sin(boot*PI)*1.3
	if k == 0:
		pos.y -= 12+sin(t*5)*5+bot.kick*9
	if k == 1:
		angle -= bot.kick*.35
		pos.x += sign_x*bot.kick*20.
		if bot.velocity.length()>0:
			pos.y -= absf(sin(t*17))*7
			angle += .08*sin(t*17)
	if k == 3:
		pos.x += sin(t*40.)*bot.pulse*.7
	draw_set_transform(pos,angle*sign_x,Vector2(sign_x,1.-fall*.7)*size*(.14+.86*boot))
	draw_texture_rect_region(ART,Rect2(-region.size.x*.5,-region.size.y,region.size.x,region.size.y),region)
	if k == 3:
		for i in bot.pulse:
			draw_line(Vector2(-42+i*43,-370),Vector2(-42+i*43,-265),Color("492037"),27.,true)
	draw_set_transform(Vector2.ZERO,0,Vector2.ONE)
