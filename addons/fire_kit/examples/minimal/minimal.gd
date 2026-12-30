extends Node3D
## A campfire, a ring that fills up while you hold Space, and a dummy that catches fire from the ground up.
##   Space (hold)  charge the ring; full, it flares. R: a ring of runes, painted by the fire
##   B             set the dummy on fire, or put it out
##   W             wind
##   Left, Right   another style for all of them

## The looks that Left and Right go through.
@export var styles: Array[FlameStyle] = []
## Seconds that the ring takes to fill, and to empty when you let go.
@export_range(0.1, 10.0, 0.1, "suffix:s") var fill_time := 1.6
@export_range(0.1, 10.0, 0.1, "suffix:s") var empty_time := 0.8
## Seconds that the fire takes to climb the dummy.
@export_range(0.1, 10.0, 0.1, "suffix:s") var catch_time := 2.5
@export var gust := Vector3(1.4, 0.0, 0.0)

var is_charging := false

var _index := 0
var _is_full := false

@onready var _campfire: Flames3D = %Campfire
@onready var _ring: Flames3D = %Ring
@onready var _runes: Flames3D = %Runes
@onready var _on_fire: Flames3D = %OnFire
@onready var _sparks: GPUParticles3D = %TipSparks
@onready var _help: Label = %Help


func _ready() -> void:
	_show_help()


func _process(delta: float) -> void:
	var ring := _runes if _runes.visible else _ring
	ring.lit = move_toward(ring.lit, 1.0 if is_charging else 0.0, delta / (fill_time if is_charging else empty_time))
	if ring.lit >= 1.0 and not _is_full:
		ring.flare(1.0, 0.8)
	_is_full = ring.lit >= 1.0
	_sparks.emitting = is_charging and not _is_full
	_sparks.global_position = _ring.tip() if ring == _ring else _sparks.global_position
	if _on_fire.burning:
		_on_fire.lit = move_toward(_on_fire.lit, 1.0, delta / catch_time)


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or key.echo:
		return
	if key.keycode == KEY_SPACE:
		is_charging = key.pressed
	if not key.pressed:
		return
	match key.keycode:
		KEY_B:
			_on_fire.burning = not _on_fire.burning
			if _on_fire.burning:
				_on_fire.lit = 0.0
		KEY_R:
			_runes.visible = not _runes.visible
			_ring.visible = not _runes.visible
			_ring.lit = 0.0
			_runes.lit = 0.0
		KEY_W:
			for fire in _fires():
				fire.wind = gust if fire.wind == Vector3.ZERO else Vector3.ZERO
		KEY_LEFT, KEY_RIGHT:
			_index = posmod(_index + (1 if key.keycode == KEY_RIGHT else -1), styles.size())
			for fire in _fires():
				fire.style = styles[_index]
			_show_help()


func _fires() -> Array[Flames3D]:
	return [_campfire, _ring, _runes, _on_fire]


func _show_help() -> void:
	var name := styles[_index].resource_path.get_file().get_basename()
	_help.text = "Space: charge    R: runes    B: burn the dummy    W: wind    Left / Right: %s" % name
