extends Node2D
## A torch that follows the mouse and leaves its flames behind, a title in flames, and a ring that fills up while you
## hold the button.
##   Left button (hold)  charge the ring; full, it flares and lights the title
##   Left, Right         another style for all of them

## The looks that Left and Right go through.
@export var styles: Array[FlameStyle] = []
## Seconds that the ring takes to fill, and to empty when you let go.
@export_range(0.1, 10.0, 0.1, "suffix:s") var fill_time := 1.2
@export_range(0.1, 10.0, 0.1, "suffix:s") var empty_time := 0.6
## Seconds that the fire takes to go over the title.
@export_range(0.1, 10.0, 0.1, "suffix:s") var catch_time := 1.5

var is_charging := false

var _index := 0
var _is_full := false

@onready var _torch: Node2D = %Torch
@onready var _flames: Flames2D = %TorchFlames
@onready var _ring: Flames2D = %Ring
@onready var _title: Flames2D = %Title
@onready var _help: Label = %Help


func _ready() -> void:
	_title.image = (%Letters as SubViewport).get_texture()
	_show_help()


func _process(delta: float) -> void:
	_ring.lit = move_toward(_ring.lit, 1.0 if is_charging else 0.0, delta / (fill_time if is_charging else empty_time))
	if _ring.lit >= 1.0 and not _is_full:
		_ring.flare(1.0, 0.8)
		_title.lit = 0.0
		_title.burning = true
	_is_full = _ring.lit >= 1.0
	if _title.burning:
		_title.lit = move_toward(_title.lit, 1.0, delta / catch_time)


func _unhandled_input(event: InputEvent) -> void:
	var motion := event as InputEventMouseMotion
	if motion != null:
		_torch.position = motion.position
	var button := event as InputEventMouseButton
	if button != null and button.button_index == MOUSE_BUTTON_LEFT:
		is_charging = button.pressed
	var key := event as InputEventKey
	if key != null and key.pressed and key.keycode in [KEY_LEFT, KEY_RIGHT]:
		_index = posmod(_index + (1 if key.keycode == KEY_RIGHT else -1), styles.size())
		for fire: Flames2D in [_flames, _ring, _title]:
			fire.style = styles[_index]
		_show_help()


func _show_help() -> void:
	var name := styles[_index].resource_path.get_file().get_basename()
	_help.text = "Move the mouse    Hold the button: charge    Left / Right: %s" % name
