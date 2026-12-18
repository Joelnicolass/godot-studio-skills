extends Node3D
## FilterKit's minimal example: a small lit scene under a ScreenFilter, the help on a canvas layer above it (never
## filtered). Left and Right change the style, Up and Down its amount, P keeps the picture's own pixels in every
## style (an override), 0 draws no style. The camera circles the scene.

const STYLES := "res://addons/filter_kit/styles/"

## Degrees a second the camera circles.
@export_range(0.0, 90.0, 1.0, "suffix:°/s") var orbit_speed := 8.0

var styles: Array[FilterStyle] = []
var index := 0
var _angle := 0.0

@onready var filter: ScreenFilter = %ScreenFilter
@onready var camera: Camera3D = %Camera
@onready var help: Label = %Help


func _ready() -> void:
	for file in ResourceLoader.list_directory(STYLES):
		if file.ends_with(".tres"):
			styles.append(load(STYLES + file) as FilterStyle)
	index = maxi(styles.find(filter.style), 0)
	show_help()


func _process(delta: float) -> void:
	_angle += deg_to_rad(orbit_speed) * delta
	camera.position = Vector3(sin(_angle), 0.0, cos(_angle)) * 9.0 + Vector3(0.0, 5.0, 0.0)
	camera.look_at(Vector3(0.0, 0.6, 0.0))


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	match key.keycode:
		KEY_RIGHT:
			step(1)
		KEY_LEFT:
			step(-1)
		KEY_UP:
			filter.amount = minf(filter.amount + 0.1, 1.0)
		KEY_DOWN:
			filter.amount = maxf(filter.amount - 0.1, 0.0)
		KEY_P:
			toggle_own_pixels()
		KEY_0:
			filter.style = null
	show_help()


## The next style (`by` 1) or the one before (-1).
func step(by: int) -> void:
	if styles.is_empty():
		return
	index = posmod(index + by, styles.size())
	filter.style = styles[index]


## Keeps the picture's own pixels in every style, or lets the styles pixelate again.
func toggle_own_pixels() -> void:
	if filter.overrides.has(&"pixel_size"):
		filter.clear_override(&"pixel_size")
	else:
		filter.set_override(&"pixel_size", 0.0)


func show_help() -> void:
	var title := filter.style.title if filter.style != null else "No style"
	var own := "on" if filter.overrides.has(&"pixel_size") else "off"
	help.text = (
		"%s   amount %.1f   own pixels %s\n← → style   ↑ ↓ amount   P own pixels   0 none" % [title, filter.amount, own]
	)
