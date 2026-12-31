extends Node3D

## A grove with the trees that the kit brings: they are nodes of the scene, as any .glb. N: day and night. W: the wind.
## Walk with the arrows, look with the mouse.

## The materials of the trees and of the bushes: what the hour and the wind of the game write in.
@export var materials: Array[ShaderMaterial] = []
@export_range(0.0, 1.0) var night := 0.0:
	set(value):
		night = value
		_show_hour()
@export var walk_speed := 4.0

var _turn := Vector2.ZERO

@onready var _sun: DirectionalLight3D = $Sun
@onready var _air: WorldEnvironment = $Air
@onready var _walker: CharacterBody3D = $Walker
@onready var _camera: Camera3D = $Walker/Camera


func _ready() -> void:
	_turn = Vector2(_walker.rotation.y, _camera.rotation.x)
	_show_hour()


func _physics_process(_delta: float) -> void:
	var way := Input.get_vector(&"ui_left", &"ui_right", &"ui_up", &"ui_down")
	_walker.velocity = _walker.basis * Vector3(way.x, 0.0, way.y) * walk_speed
	_walker.move_and_slide()


func _unhandled_input(event: InputEvent) -> void:
	var motion := event as InputEventMouseMotion
	if motion != null and motion.button_mask != 0:
		_turn -= motion.relative * 0.004
		_turn.y = clampf(_turn.y, -1.2, 1.4)
		_walker.rotation.y = _turn.x
		_camera.rotation.x = _turn.y
	elif event.is_action_pressed(&"ui_cancel"):
		get_tree().quit()
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	if key.keycode == KEY_N:
		create_tween().tween_property(self, "night", 1.0 - roundf(night), 2.0)
	elif key.keycode == KEY_W:
		for material in materials:
			var strength: float = material.get_shader_parameter(&"wind_strength")
			material.set_shader_parameter(&"wind_strength", 0.3 if strength > 1.0 else strength + 0.6)


# The trees fade with the hour: it is one more thing that the game's day writes.
func _show_hour() -> void:
	if not is_node_ready():
		return
	for material in materials:
		material.set_shader_parameter(&"night", night)
	_sun.light_energy = lerpf(3.0, 0.5, night)
	_sun.light_color = Color(1.0, 0.95, 0.86).lerp(Color(0.73, 0.82, 1.0), night)
	_air.environment.background_energy_multiplier = lerpf(1.0, 0.04, night)
	_air.environment.fog_light_color = Color(0.72, 0.78, 0.82).lerp(Color(0.04, 0.05, 0.07), night)
