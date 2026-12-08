class_name LightShafts
extends MeshInstance3D

## God rays on the screen from `light`: they stream out between the trunks, the branches and the doll
## toward the viewer (light_shafts.gdshader, on a quad that covers the screen wherever this node is).
## Its look is the material's: intensity, glow size, reach, decay.

## Where the rays come from (the backlight behind the trees).
@export var light: Node3D


func _process(_delta: float) -> void:
	if light != null and is_visible_in_tree():
		(material_override as ShaderMaterial).set_shader_parameter(&"light_world", light.global_position)
