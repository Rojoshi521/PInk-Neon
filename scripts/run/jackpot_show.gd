extends RefCounted
## The paused reward picker owns the clock. No timers survive a closed prize.
const Metro = preload("res://scripts/metro_ui.gd")
const GOLD := Color("ffce49")
const PINK := Color("ff409b")
const AQUA := Color("55f6ee")
const INK := Color("110b22")
const STOPS := [.48,.87,1.32]
const REVEAL := 2.15


static func cues(before: float, now: float):
	for i in 3:
		if before<STOPS[i] and now>=STOPS[i]:
			MenuAudio.play("slot",[.8,1.,1.2][i])
			if i==2:
				MenuAudio.play("jackpot")
	if before<REVEAL and now>=REVEAL:
		MenuAudio.play("reveal")


static func _text(c: Control, y: float, caption: String, px: int, color: Color):
	c.draw_string(Metro.font(),Vector2(-540,y),caption,HORIZONTAL_ALIGNMENT_CENTER,1080,px,color)


static func _symbol(c: Control, p: Vector2, id: int, color: Color):
	match id:
		0:
			var pts := PackedVector2Array([p+Vector2(-43,-36),p+Vector2(-43,-52),p+Vector2(44,-52),p+Vector2(4,10),p+Vector2(-6,53)])
			c.draw_polyline(pts,Color(color,.18),44,true)
			c.draw_polyline(pts,color,29,true)
			c.draw_polyline(pts,Color.WHITE,7,true)
			c.draw_line(p-Vector2(20,0),p+Vector2(34,0),color,12,true)
		1:
			c.draw_polyline([p+Vector2.UP*53,p+Vector2.RIGHT*48,p+Vector2.DOWN*53,p+Vector2.LEFT*48,p+Vector2.UP*53],AQUA,14,true)
			c.draw_circle(p,12,Color.WHITE)
		2:
			c.draw_polyline([p+Vector2(-24,20),p+Vector2(18,-44),p+Vector2(25,20)],AQUA,8,true)
			for x in [-24,24]:
				c.draw_circle(p+Vector2(x,23),27,PINK,true,-1,true)
				c.draw_circle(p+Vector2(x-9,13),7,Color.WHITE)
		3:
			c.draw_circle(p,47,GOLD,false,13,true)
			c.draw_line(p+Vector2.UP*24,p+Vector2.DOWN*24,GOLD,15,true)


static func _cabinet(c: Control,t: float):
	var won: bool = t>=STOPS[2]
	var trim := GOLD if won else PINK
	var outer := Rect2(-377,-172,754,344)
	c.draw_rect(outer.grow(12),Color(trim,.15))
	c.draw_rect(outer,INK)
	c.draw_rect(outer,trim,false,5)
	c.draw_rect(outer.grow(-12),Color(trim,.44),false,2)
	for i in 3:
		var x := (i-1)*210.
		var stop: float = STOPS[i]
		var color: Color = [PINK,GOLD,AQUA][i]
		var r := Rect2(x-95,-114,190,228)
		c.draw_rect(r,Color("291538") if t>=stop else Color("161533"))
		# Decelerate into an exact seven, with a short spring on each latch.
		var distance := maxf(stop-t,0.)
		var turns := distance*5.8+distance*distance*2.5
		var bounce := 12*sin(36*(t-stop))*exp(-13*maxf(t-stop,0.)) if t>=stop else 0.
		for j in range(-1,2):
			var y := (j-fmod(turns,1.))*178.+bounce
			if absf(y)<114:
				var squash := minf(1.,(114.-absf(y))/78.)
				c.draw_set_transform(c.size*.5+Vector2(x,y),0,Vector2(1,squash))
				_symbol(c,Vector2.ZERO,posmod(floori(turns)+j,4),color)
				c.draw_set_transform(c.size*.5)
		c.draw_rect(Rect2(x-99,-171,198,57),INK)
		c.draw_rect(Rect2(x-99,114,198,57),INK)
		c.draw_rect(r,color if t>=stop else Color("695282"),false,5)
	for side in [-1,1]:
		for i in 21:
			var on := posmod(i-floori(t*12),4)<2
			c.draw_circle(Vector2((i-10)*32,side*142),7,Color.WHITE if on else trim,true,-1,true)
		c.draw_colored_polygon([Vector2(side*322,0),Vector2(side*355,-21),Vector2(side*355,21)],trim)
	c.draw_rect(outer,trim,false,5)
	_text(c,-224,"JACKPOT!" if won else "PINK NEON",76 if won else 46,trim)
	_text(c,248,"LEGENDARY CHIP" if won else "SPINNING",28,Metro.WHITE)


static func draw(c: Control, t: float):
	var center := c.size*.5
	var elapsed: float = t-STOPS[2]
	c.draw_set_transform(center)
	for i in 24:
		var angle := i*TAU/24.+t*.12
		var dir := Vector2.from_angle(angle)
		var v := dir.orthogonal()
		c.draw_colored_polygon([dir*100,dir*1250+v*69,dir*1250-v*69],Color(PINK,.065))
	if elapsed>=0:
		for i in 84:
			var age := fmod(elapsed,2.6)-i*.006
			if age<0:
				continue
			var speed := 155.+(i*157%790)
			var at := Vector2((1 if i%2 else -1)*speed*age,630*age*age-(650+i*107%515)*age)
			if absf(at.x)>center.x+30 or absf(at.y)>center.y+30:
				continue
			# Keep the title and claim instructions clear during the burst.
			if absf(at.x)<420 and at.y < -186 and at.y > -430:
				continue
			c.draw_set_transform(center+at,i+t*2,Vector2(.2+.8*absf(sin(i+t*7)),1))
			c.draw_circle(Vector2.ZERO,15,Color("ae5518"))
			c.draw_circle(Vector2.ZERO,12,GOLD)
			c.draw_line(Vector2.UP*7,Vector2.DOWN*7,Color.WHITE,4)
	c.draw_set_transform(center)
	if t<REVEAL:
		_cabinet(c,t)
	else:
		_text(c,-341,"JACKPOT!",58,GOLD)
		for side in [-1,1]:
			for i in 3:
				var at := Vector2(side*(239+64*i),-362)
				c.draw_set_transform(center+at,0,Vector2.ONE*.39)
				_symbol(c,Vector2.ZERO,0,[PINK,GOLD,AQUA][i])
	c.draw_set_transform(Vector2.ZERO)
