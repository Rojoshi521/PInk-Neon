extends Camera2D
## Follows the player. Z zooms in, X zooms out.
## Tap for one step; hold to keep zooming.

@export var min_zoom: float = 0.5   ## Furthest out (smaller = see more of the world).
@export var max_zoom: float = 3.0   ## Closest in.
@export var zoom_step: float = 1.25 ## How much one tap zooms.
@export var hold_rate: float = 2.0  ## While held: how many times closer/further per second.
@export var smoothness: float = 10.0 ## How quickly the camera glides to the new zoom.
@export var shake_strength: float = 1.0 ## 0 = no screen shake when shooting.
@export var shake_fade: float = 40.0    ## How quickly a shake dies down.

const HOLD_DELAY := 0.3 # Seconds a key must be held before continuous zooming starts.

var target_zoom := 1.0
var hold_time := 0.0
var _shake := 0.0
var _kick := Vector2.ZERO
var _finish := Vector2.ZERO
var _finish_left := 0.


func impact(dir: Vector2,strength: float):
	if not Settings.screen_shake or not Settings.kick_strength: return
	_kick = (_kick+dir.normalized()*strength).limit_length(12.)


func finish_boss(at: Vector2):
	if not Settings.screen_shake or not Settings.kick_strength: return
	if is_instance_valid(secondary_focus): _release_focus()
	_finish = at
	_finish_left = .85


func reset_impact():
	_kick = Vector2.ZERO
	if _finish_left>0.:
		_finish_left = 0.
		_release_focus()


var secondary_focus: Node2D
var _intro_time := 0.


func frame_boss(boss: Node2D):
	if is_instance_valid(secondary_focus):
		_release_focus()
	secondary_focus = boss
	boss.tree_exiting.connect(_release_focus, CONNECT_ONE_SHOT)
	_intro_time = 1.85
	_frame_arena(1.)
	reset_smoothing()


func _frame_arena(weight: float):
	var view := get_viewport_rect().size
	# Include the roof ornament and the front fascia, below the health bar.
	var wide := minf(view.x/3240.,view.y*.82/2360.)
	var center: Vector2 = secondary_focus.arena.global_position+Vector2(0,315.-view.y*.053/wide)
	zoom = zoom.lerp(Vector2.ONE*wide,weight)
	# Interpolate in screen space so the rider never dips behind the hotbar.
	position = position.lerp(center-get_parent().global_position,weight*wide/zoom.x)


func _release_focus():
	if is_instance_valid(secondary_focus) and secondary_focus.tree_exiting.is_connected(_release_focus):
		secondary_focus.tree_exiting.disconnect(_release_focus)
	secondary_focus = null
	_intro_time = 0.
	position = Vector2(0,get_parent().CAMERA_HEIGHT-get_parent().height)
	zoom = Vector2.ONE*target_zoom
	reset_smoothing()


func _ready() -> void:
	target_zoom = zoom.x


func _process(delta: float) -> void:
	var direction := 0.0 # +1 = zooming in, -1 = zooming out
	if Input.is_action_pressed("zoom_in"):
		direction += 1.0
	if Input.is_action_pressed("zoom_out"):
		direction -= 1.0

	if Input.is_action_just_pressed("zoom_in"):
		target_zoom *= zoom_step
	if Input.is_action_just_pressed("zoom_out"):
		target_zoom /= zoom_step

	if direction != 0.0:
		hold_time += delta
		if hold_time > HOLD_DELAY:
			target_zoom *= pow(hold_rate, direction * delta)
	else:
		hold_time = 0.0

	target_zoom = clampf(target_zoom, min_zoom, max_zoom)
	if is_instance_valid(secondary_focus) and (direction or not is_instance_valid(secondary_focus.arena) or secondary_focus.arena.is_queued_for_deletion()):
		_release_focus()
	var framing := target_zoom
	if is_instance_valid(secondary_focus):
		# Keep both the crown and the warning beneath the rider away from the HUD.
		var between: Vector2 = secondary_focus.global_position-get_parent().global_position
		var size := get_viewport_rect().size
		var top := minf(-190.-get_parent().height,between.y-secondary_focus.nameplate_height-secondary_focus.height-26.)
		var bottom := maxf(0.,between.y)+55.
		var fit := minf(size.x*.80/(absf(between.x)+560.),size.y*.68/(bottom-top))
		framing = minf(target_zoom,maxf(min_zoom,fit))
		var aim := Vector2(between.x*.5,(top+bottom)*.5)
		position = aim if _intro_time>0. else position.lerp(aim,1.-exp(-7.*delta))
	var z := lerpf(zoom.x, framing, 1.0 - exp(-smoothness * delta))
	zoom = Vector2(z, z)
	if _intro_time>0. and is_instance_valid(secondary_focus):
		_intro_time = maxf(0.,_intro_time-delta)
		zoom = Vector2.ONE*framing
		_frame_arena(smoothstep(0.,1.18,_intro_time))

	if _finish_left>0.:
		_finish_left = maxf(0.,_finish_left-delta)
		var weight := smoothstep(0.,.47,_finish_left)*smoothstep(0.,.12,.85-_finish_left)*Settings.kick_strength*.01
		var home := Vector2(0,get_parent().CAMERA_HEIGHT-get_parent().height)
		var shift: Vector2 = (_finish-get_parent().global_position-home).limit_length(460.)
		position = home+shift*weight
		zoom *= 1.+.12*weight*delta*8.
	# Screen shake: jiggle the view, fading out quickly.
	if _shake > 0.0:
		_shake = maxf(_shake - shake_fade * delta, 0.0)
		offset = Vector2(randf_range(-1, 1), randf_range(-1, 1)) * _shake
	else:
		offset = Vector2.ZERO
	if not _kick.is_zero_approx():
		offset += _kick
		_kick = _kick.move_toward(Vector2.ZERO,delta*67.)
	offset *= Settings.kick_strength*.01 if Settings.screen_shake else 0.



## Shakes the screen. Bigger amount = harder shake (in pixels).
func shake(amount: float) -> void:
	_shake = maxf(_shake, amount * shake_strength)
