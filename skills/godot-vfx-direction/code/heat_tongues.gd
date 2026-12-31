class_name HeatTongues
extends Node3D
## Hot air rising from something that burns: it bends the picture and opens its colours, in the shape of flames. It is
## several small warps that are born wide at the bottom, snake up, thin out and begin again elsewhere: a single big one
## would read as a circle. Copy it into the game and hang it from what burns.
##
## It needs FilterKit in the game, and a ScreenFilter whose style warps (its Warp group: `warp_bend`, `warp_smear`).

@export_group("Shape")
## How many at once. FilterKit draws 8 on the whole screen, whoever they belong to.
@export_range(1, 8) var count := 5
## How far up they get.
@export_range(0.1, 10.0, 0.05, "or_greater", "suffix:m") var height := 2.0
## How far from the middle they are born.
@export_range(0.0, 5.0, 0.01, "or_greater", "suffix:m") var spread := 0.32
## How big each one is as it is born, and as it dies.
@export_range(0.01, 5.0, 0.01, "or_greater", "suffix:m") var bottom_radius := 0.5
@export_range(0.01, 5.0, 0.01, "or_greater", "suffix:m") var top_radius := 0.14
## How ragged their outline is.
@export_range(0.0, 1.0, 0.01) var fray := 0.9

@export_group("Motion")
## How long one takes to get to the top.
@export_range(0.05, 5.0, 0.01, "suffix:s") var rise_s := 0.45

@export_group("Strength")
## How much they bend the picture: 1 shows, 5 is for a death.
@export_range(0.0, 8.0, 0.05, "or_greater") var strength := 5.5
## How much is left of the fire that makes them, 0 to 1. Lower it with the fire: air that boils alone reads as stains.
@export_range(0.0, 1.0, 0.01) var heat := 1.0

var _tongues: Array[ScreenWarp3D] = []
var _births: Array[Vector3] = []
# How far up each one is, 0 to 1.
var _rises: Array[float] = []


func _ready() -> void:
	for i in count:
		var tongue := ScreenWarp3D.new()
		tongue.strength = 0.0
		add_child(tongue)
		_tongues.append(tongue)
		_births.append(_new_birth())
		_rises.append(float(i) / count)


func _process(delta: float) -> void:
	for i in _tongues.size():
		# Each at its own pace, or they would rise together.
		_rises[i] += delta / (rise_s * (0.8 + 0.12 * i))
		if _rises[i] >= 1.0:
			_rises[i] = fmod(_rises[i], 1.0)
			_births[i] = _new_birth()
		var up := _rises[i]
		var sway := Vector3(sin(up * 7.0 + i * 2.1), 0.0, cos(up * 6.0 + i * 1.3)) * 0.07 * height * up
		var tongue := _tongues[i]
		tongue.position = _births[i] + Vector3.UP * height * pow(up, 0.8) + sway
		tongue.radius = lerpf(bottom_radius, top_radius, up)
		tongue.fray = fray
		tongue.strength = strength * sin(PI * sqrt(up)) * heat


func _new_birth() -> Vector3:
	return Vector3(randf_range(-spread, spread), 0.0, randf_range(-spread, spread))
