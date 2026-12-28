@tool
@icon("res://addons/prop_kit/icons/prop_tree_3d.svg")
class_name PropTree3D
extends StaticBody3D

## A tree ready to plant: drag one of the scenes of `trees/` into yours, or put it in the variants of a PropScatter3D.
## It shows its near or its lighter mesh by distance, one melting into the other, and casts the shadow of a mesh of its
## own, much lighter. The crown takes the light by masses of leaves: the normals are in the model. PropBatch3D leaves
## these trees alone: the engine already draws equal meshes together, and each one needs its own distance.
## Your own tree works too: a scene with the meshes `Near`, `Middle`, `Crown` and `Shadow` (all of them optional).

# Between which levels each mesh is drawn, as the models have it written for the shaders.
const PARTS: Dictionary[String, Vector2i] = {"Near": Vector2i(0, 1), "Middle": Vector2i(1, 2), "Crown": Vector2i(0, 2)}

# The meshes of each scene by name: thousands of trees open their scene once.
static var _meshes: Dictionary[PackedScene, Dictionary] = {}

## The tree: a scene with its meshes.
@export var model: PackedScene:
	set(value):
		model = value
		_refresh()
## What climbs it and hangs from it, if anything: the same kind of scene.
@export var vines: PackedScene:
	set(value):
		vines = value
		_refresh()
@export var has_vines := true:
	set(value):
		has_vines = value
		_refresh()
## How far each level is shown. Share one between all the trees.
@export var levels: PropTreeLevels:
	set(value):
		if levels and levels.changed.is_connected(_refresh):
			levels.changed.disconnect(_refresh)
		levels = value
		if levels:
			levels.changed.connect(_refresh)
		_refresh()

var _shown: Array[MeshInstance3D] = []


func _ready() -> void:
	_refresh()


func _refresh() -> void:
	if not is_node_ready():
		return
	for old in _shown:
		old.queue_free()
	_shown.clear()
	if not levels:
		levels = PropTreeLevels.new()
		return
	for scene: PackedScene in [model, vines if has_vines else null]:
		if scene:
			var meshes := _meshes_of(scene)
			for part: String in meshes:
				_show(part, meshes[part])


func _show(part: String, mesh: Mesh) -> void:
	var shown := MeshInstance3D.new()
	shown.mesh = mesh
	if part == "Shadow":
		shown.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		shown.visibility_range_end = maxf(levels.shadow_m, 0.01)
	elif part in PARTS:
		shown.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_limit(shown, PARTS[part])
		for i in mesh.get_surface_count():
			_tell(mesh.surface_get_material(i) as ShaderMaterial)
	add_child(shown, false, Node.INTERNAL_MODE_BACK)
	_shown.append(shown)


# The engine leaves out what is not drawn at all, and the shader melts what is close to a limit. The engine measures up
# to the middle of the mesh, and the shader up to its foot.
func _limit(shown: MeshInstance3D, between: Vector2i) -> void:
	var limits: Array[float] = [0.0, levels.near_m, levels.end_m()]
	var size := global_basis.get_scale().x
	var middle := shown.mesh.get_aabb().get_center() * size
	var aside := Vector2(middle.x, middle.z).length()
	if between.y < 2 or levels.far_m > 0.0:
		var end := limits[between.y] + levels.melt_m * 0.5
		shown.visibility_range_end = Vector2(end + aside, middle.y).length() + 0.5
	if between.x > 0:
		shown.visibility_range_begin = maxf(0.0, limits[between.x] - levels.melt_m * 0.5 - aside - 0.5)


func _tell(material: ShaderMaterial) -> void:
	if not material:
		return
	material.set_shader_parameter(&"levels_m", Vector2(levels.near_m, levels.end_m()))
	material.set_shader_parameter(&"overlap_m", levels.melt_m)
	material.set_shader_parameter(&"smooth_over_time", _smooths_over_time(get_viewport()))


static func _smooths_over_time(view: Viewport) -> bool:
	return (
		view.use_taa
		or view.scaling_3d_mode in [Viewport.SCALING_3D_MODE_FSR2, Viewport.SCALING_3D_MODE_METALFX_TEMPORAL]
	)


static func _meshes_of(scene: PackedScene) -> Dictionary:
	if scene not in _meshes:
		var found: Dictionary[String, Mesh] = {}
		var open := scene.instantiate()
		for each: MeshInstance3D in open.find_children("*", "MeshInstance3D", true, false):
			found[String(each.name)] = each.mesh
		open.free()
		_meshes[scene] = found
	return _meshes[scene]
