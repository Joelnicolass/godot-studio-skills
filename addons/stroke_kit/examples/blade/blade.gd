extends Node3D
## A sword whose tip draws its own slash: the Stroke3D follows the Tip marker and its animation turns `tracing` on and
## off. Click or Space swings it; 1 to 4 change the style.

## The styles that 1 to 4 give the slash.
@export var styles: Array[StrokeStyle] = []

@onready var stroke: Stroke3D = %Stroke3D
@onready var animation: AnimationPlayer = %AnimationPlayer


func _unhandled_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	var key := event as InputEventKey
	if click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
		swing()
	elif key != null and key.pressed and not key.echo:
		if key.keycode == KEY_SPACE:
			swing()
		elif key.keycode >= KEY_1 and key.keycode < KEY_1 + styles.size():
			stroke.style = styles[key.keycode - KEY_1]
			swing()


func swing() -> void:
	stroke.pattern += 1
	animation.stop()
	animation.play(&"swing")
