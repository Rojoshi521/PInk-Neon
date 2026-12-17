extends SceneTree
## Render five seconds of the actual floor animations at 15 fps.
const Paint = preload("res://scripts/map/terrain_paint.gd")
const NAMES := ["Water","Oil","Ice","Electrified Floor","Gravity Well","Conveyor Belt",
	"Slime","Heated Metal","Flux Field","Healing Station","Regenerative Garden"]
var frame := 0


func _initialize():
	call_deferred("_run")


func _run():
	var canvas := Node2D.new()
	canvas.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	root.add_child(canvas)
	canvas.draw.connect(_draw.bind(canvas))
	for i in 75:
		frame = i
		canvas.queue_redraw()
		await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		image.save_png("res://tests/results/surface_%03d.png" % i)
	quit()


func _draw(c: Node2D):
	var font := ThemeDB.fallback_font
	c.draw_rect(Rect2(0,0,1920,1080),Color("101125"))
	c.draw_string(font,Vector2(80,145),"PINK NEON   /   1.1",0,380,28,Color("ff67af"))
	c.draw_string(font,Vector2(80,212),"Street terrain",0,400,49,Color("edf4ff"))
	c.draw_line(Vector2(80,248),Vector2(385,248),Color("68efda"),4)
	var time := frame/15.
	var i := 0
	for kind in Paint.Surfaces.INDEX:
		var n := i+1
		var p := Vector2(240+480*(n%4),147+350*(n/4))
		var tile := {"kind":kind,"axis":Vector2i.RIGHT,"charge":0.,"burn":0.,
			"heat":clampf(minf(time*.5,(5.-time)*.5),0.,1.)}
		if kind in ["water","shock"] and time>=4.25:
			tile.charge = 4.85
		if kind=="oil" and time>=2.5:
			tile.burn = 4.5
		Paint.floor_tile(c,tile,p,time,time>=3.,kind=="clinic" and time>3.5)
		if tile.charge>time or tile.burn>time:
			Paint.plume(c,tile,p,time)
		c.draw_string(font,p+Vector2(-228,143),NAMES[i],HORIZONTAL_ALIGNMENT_CENTER,456,31,Color("ebefff"))
		i+=1
