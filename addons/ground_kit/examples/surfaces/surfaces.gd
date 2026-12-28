extends Node3D

## Mud, sand and snow side by side, on a ground with some slope. Two walkers go around and leave their marks on the
## three. Click to press the ground with a round weight.

const WEIGHT := preload("res://addons/ground_kit/marks/round.tres")
const SIDE := 128
const AREA := Rect2(-32.0, -32.0, 64.0, 64.0)

var _time := 0.0

@onready var _ground: SoftGround3D = $SoftGround3D
@onready var _camera: Camera3D = $Camera3D
@onready var _walkers: Array[Node3D] = [$Boots, $BareFeet]


func _ready() -> void:
	var noise := FastNoiseLite.new()
	noise.frequency = 0.05
	var heights := Image.create_empty(SIDE, SIDE, false, Image.FORMAT_RF)
	var cover := Image.create_empty(SIDE, SIDE, false, Image.FORMAT_RGBA8)
	for y in SIDE:
		for x in SIDE:
			var at := AREA.position + Vector2(x + 0.5, y + 0.5) / SIDE * AREA.size
			heights.set_pixel(x, y, Color(noise.get_noise_2dv(at) * 0.8, 0.0, 0.0))
			var across := at.x + noise.get_noise_2dv(at * 4.0) * 1.5
			var mud := 1.0 - smoothstep(-1.6, -1.0, across)
			var snow := smoothstep(1.0, 1.6, across)
			cover.set_pixel(x, y, Color(mud, 1.0 - mud - snow, snow, 0.0))
	_ground.set_shape(heights, cover, AREA)


func _physics_process(delta: float) -> void:
	_time += delta
	for i in _walkers.size():
		var angle := _time * (0.45 if i == 0 else -0.38) + PI
		var at := Vector3(cos(angle) * (3.4 - i * 0.9), 0.0, sin(angle) * (1.5 - i * 0.5))
		at.y = _ground.height_at(at)
		_walkers[i].global_position = at


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		var from := _camera.project_ray_origin(event.position)
		var to := from + _camera.project_ray_normal(event.position) * 60.0
		var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to))
		if hit:
			_ground.press(WEIGHT, hit["position"])
