extends Node3D
## A lens that looks for something: the ScreenFilter keeps a round spot clear over a lantern that sways, and its style
## says what happens to the rest. 1 is a lens (dark, out of focus and boiling), 2 a scope (black, with a cut). While
## Space is held it charges: the spot closes and the air around it boils harder and farther out.

## The styles that 1 and 2 give the filter.
@export var looks: Array[FilterStyle] = []
## What the spot leaves clear around the lantern, and that share of it when it is charged.
@export_range(0.1, 5.0, 0.05, "suffix:m") var clear_radius := 0.9
@export_range(0.1, 1.0, 0.05) var closed := 0.6
## How hard the air boils outside, still and charged, and the seconds a charge takes.
@export_range(0.0, 4.0, 0.1) var calm_stir := 0.4
@export_range(0.0, 4.0, 0.1) var charged_stir := 2.0
## How far from the rim it boils, still and charged, in sizes of the spot.
@export_range(0.0, 6.0, 0.1) var calm_reach := 0.3
@export_range(0.0, 6.0, 0.1) var charged_reach := 1.6
@export_range(0.05, 10.0, 0.05, "suffix:s") var charge_time := 1.5
## How far the lantern goes to each side, and the seconds it takes to come back.
@export_range(0.0, 5.0, 0.1, "suffix:m") var sway := 1.8
@export_range(1.0, 60.0, 0.5, "suffix:s") var sway_time := 9.0

var _time := 0.0
var _charge := 0.0
var _is_charging := false

@onready var filter: ScreenFilter = %ScreenFilter
@onready var lantern: Node3D = %Lantern
@onready var camera: Camera3D = %Camera


func _process(delta: float) -> void:
	_time += delta
	lantern.position.x = sway * sin(_time * TAU / sway_time)
	_charge = move_toward(_charge, 1.0 if _is_charging else 0.0, delta / charge_time)
	follow()


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or key.echo:
		return
	if key.keycode == KEY_SPACE:
		_is_charging = key.pressed
	elif key.keycode == KEY_1 and key.pressed:
		filter.style = looks[0]
	elif key.keycode == KEY_2 and key.pressed:
		filter.style = looks[1]


## Puts the spot over the lantern, as the camera sees it now.
func follow() -> void:
	var at := lantern.global_position
	# What is behind the camera has a place on the screen too, and it is not where it is.
	if camera.is_position_behind(at):
		filter.spot_strength = 0.0
		return
	var size := camera.get_viewport().get_visible_rect().size
	var middle := camera.unproject_position(at)
	var rim := camera.unproject_position(at + camera.global_basis.y * clear_radius)
	filter.spot_center = middle / size
	filter.spot_radius = middle.distance_to(rim) / size.y * lerpf(1.0, closed, _charge)
	filter.spot_stir = lerpf(calm_stir, charged_stir, _charge)
	filter.spot_reach = lerpf(calm_reach, charged_reach, _charge)
	filter.spot_strength = 1.0
