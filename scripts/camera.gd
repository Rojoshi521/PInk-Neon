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
	var z := lerpf(zoom.x, target_zoom, 1.0 - exp(-smoothness * delta))
	zoom = Vector2(z, z)

	# Screen shake: jiggle the view, fading out quickly.
	if _shake > 0.0:
		_shake = maxf(_shake - shake_fade * delta, 0.0)
		offset = Vector2(randf_range(-1, 1), randf_range(-1, 1)) * _shake
	else:
		offset = Vector2.ZERO



## Shakes the screen. Bigger amount = harder shake (in pixels).
func shake(amount: float) -> void:
	_shake = maxf(_shake, amount * shake_strength)
