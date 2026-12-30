extends Node3D
## A pot of coals with a ScreenWarp3D over them: the ScreenFilter warps the picture around it as its style says. 1 is
## hot air, 2 something that should not be there (its colours apart); Space fades it out and in. 3 is a daze: the whole
## picture goes adrift, seen twice, and calms down.

## The styles that 1 and 2 give the filter.
@export var looks: Array[FilterStyle] = []
## Seconds the warp takes to come or go.
@export_range(0.0, 5.0, 0.1, "suffix:s") var fade_time := 0.8
## How far adrift a daze takes the picture, how much of it is seen twice, and the seconds it lasts.
@export_range(0.0, 5.0, 0.1) var daze_adrift := 2.0
@export_range(0.0, 1.0, 0.01) var daze_echoes := 0.75
@export_range(0.1, 20.0, 0.1, "suffix:s") var daze_time := 4.0
## How far the camera sways to each side, and the seconds a sway takes.
@export_range(0.0, 60.0, 1.0, "degrees") var sway := 18.0
@export_range(1.0, 60.0, 0.5, "suffix:s") var sway_time := 14.0

var _time := 0.0
var _tween: Tween
var _daze: Tween

@onready var filter: ScreenFilter = %ScreenFilter
@onready var warp: ScreenWarp3D = %ScreenWarp3D
@onready var pivot: Node3D = %Pivot


func _process(delta: float) -> void:
	_time += delta
	pivot.rotation.y = deg_to_rad(sway) * sin(_time * TAU / sway_time)


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	match key.keycode:
		KEY_1:
			show_look(0)
		KEY_2:
			show_look(1)
		KEY_3:
			daze()
		KEY_SPACE:
			fade(0.0 if warp.strength > 0.5 else 1.0)


## Gives the filter one of `looks`.
func show_look(index: int) -> void:
	filter.style = looks[index]


## Takes the warp's strength to `to` in `fade_time`.
func fade(to: float) -> void:
	if _tween != null:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(warp, "strength", to, fade_time)


## The whole picture goes adrift and calms down: a quarter of `daze_time` to come, the rest to leave.
func daze() -> void:
	if _daze != null:
		_daze.kill()
	_daze = create_tween().set_trans(Tween.TRANS_SINE).set_parallel()
	_daze.tween_property(filter, "adrift", daze_adrift, daze_time * 0.25)
	_daze.tween_property(filter, "echoes", daze_echoes, daze_time * 0.25)
	_daze.chain().tween_property(filter, "adrift", 0.0, daze_time * 0.75)
	_daze.tween_property(filter, "echoes", 0.0, daze_time * 0.75)
