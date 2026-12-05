@tool
@icon("res://addons/grass_kit/icons/grass_wind_particles.svg")
class_name GrassWindParticles
extends Node3D

## The wind particles (`wind_particles.tscn`): pollen, small leaves and streaks that drift with
## GrassKit's wind, born in one box around this node. Put the scene under the camera. Each emitter
## keeps its own look (size, colour, speeds) in its `wind_drift.gdshader` material; the box and how
## many show are set here, for all of them. A game's quality setting scales `amount_ratio`.

## Centre of the box where particles are born, from this node (m): x right, y up, z back, so -z is
## ahead of the camera. It turns with the camera's heading, never its pitch.
@export var box_center_m := Vector3(0.0, 3.0, -20.0):
	set(value):
		box_center_m = value
		_apply()
## Half size of that box on each axis (m).
@export var box_half_m := Vector3(8.0, 2.5, 14.0):
	set(value):
		box_half_m = value
		_apply()
## Share of each emitter's particles that show (a quality setting: 1 all, 0 none).
@export_range(0.0, 1.0, 0.01) var amount_ratio := 1.0:
	set(value):
		amount_ratio = value
		_apply()


func _ready() -> void:
	_apply()


## The emitters under this node.
func emitters() -> Array[GPUParticles3D]:
	var out: Array[GPUParticles3D] = []
	for child in get_children():
		if child is GPUParticles3D:
			out.append(child as GPUParticles3D)
	return out


func _apply() -> void:
	if not is_inside_tree():
		return
	for particles in emitters():
		particles.amount_ratio = amount_ratio
		var process := particles.process_material as ShaderMaterial
		if process != null:
			process.set_shader_parameter(&"box_center_m", box_center_m)
			process.set_shader_parameter(&"box_half_m", box_half_m)
