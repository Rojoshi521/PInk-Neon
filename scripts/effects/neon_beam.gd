extends "res://scripts/effects/prism_beam.gd"


func _draw() -> void:
	if is_instance_valid(source) and source._move == "beam":
		from = source.beam_origin()
	var power := 1-smoothstep(.45,1,_t/life)
	var width := (54+sin(_t*83)*4)*power
	if width <= 0 or from.distance_to(to) < 1:
		return
	var normal := (to-from).normalized().orthogonal()
	draw_line(from,to,Color(1,.03,.57,.23*power),width*1.65,true)
	draw_line(from,to,Color(1,.01,.35,.93*power),width,true)
	for s in [-1,1]:
		var path := PackedVector2Array()
		for j in 41:
			var pos := from.lerp(to,j/40.0)
			path.append(pos+normal*s*width*(.47+.085*sin(j*1.8-_t*55)))
		draw_polyline(path,Color(1,.37,.9,power),3,true)
	draw_line(from,to,Color(1,.83,.97,power),width*.43,true)
	for pt in [from,to]:
		draw_circle(pt,width*.68,Color(1,.06,.64,.52*power))
		draw_circle(pt,width*.32,Color(1,.9,1,power))
