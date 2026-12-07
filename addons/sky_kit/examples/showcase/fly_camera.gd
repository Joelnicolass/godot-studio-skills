extends Camera3D
## A camera that flies: hold the right mouse button and move the mouse to look, WASD to move, E and Q
## up and down, Shift faster, the mouse wheel changes the speed. The example's own: a game has its
## camera.

## Metres a second.
@export_range(1.0, 2000.0, 1.0, "or_greater", "suffix:m/s") var speed := 40.0
## How much faster with Shift.
@export_range(1.0, 50.0, 0.1) var fast := 8.0
## Degrees a pixel of mouse motion turns the view.
@export_range(0.01, 1.0, 0.01) var turn := 0.2
## The lowest it flies, in metres.
@export var floor_height := 1.0

var _yaw := 0.0
var _pitch := 0.0


func _ready() -> void:
	_yaw = rotation.y
	_pitch = rotation.x


## Turns the view to [param pitch] and [param yaw] (radians), as the mouse would.
func look(pitch: float, yaw: float) -> void:
	_pitch = clampf(pitch, -PI * 0.49, PI * 0.49)
	_yaw = yaw
	rotation = Vector3(_pitch, _yaw, 0.0)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var button := event as InputEventMouseButton
		if button.button_index == MOUSE_BUTTON_RIGHT:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if button.pressed else Input.MOUSE_MODE_VISIBLE
		elif button.pressed and button.button_index == MOUSE_BUTTON_WHEEL_UP:
			speed = minf(speed * 1.25, 2000.0)
		elif button.pressed and button.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			speed = maxf(speed / 1.25, 1.0)
	elif event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var motion := (event as InputEventMouseMotion).relative
		_yaw -= deg_to_rad(motion.x * turn)
		_pitch = clampf(_pitch - deg_to_rad(motion.y * turn), -PI * 0.49, PI * 0.49)
		rotation = Vector3(_pitch, _yaw, 0.0)


func _process(delta: float) -> void:
	var move := Vector3.ZERO
	move.x = float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A))
	move.z = float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W))
	var rise := float(Input.is_physical_key_pressed(KEY_E)) - float(Input.is_physical_key_pressed(KEY_Q))
	if move == Vector3.ZERO and rise == 0.0:
		return
	var step := speed * (fast if Input.is_physical_key_pressed(KEY_SHIFT) else 1.0) * delta
	global_position += (global_basis * move.normalized() + Vector3.UP * rise) * step
	global_position.y = maxf(global_position.y, floor_height)
