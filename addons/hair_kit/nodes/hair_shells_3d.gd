@tool
@icon("res://addons/hair_kit/icons/hair_shells_3d.svg")
class_name HairShells3D
extends MeshInstance3D

## Short hair that stands up from a mesh: fur, a pelt, stubble, a buzz cut, a fuzzy carpet. It draws
## its parent's mesh again `shells` times, each copy a little further out (fur shells), skinned as its
## parent is, with a fur material that grows strands through the copies. In 3 steps:
## 1. Add it under a MeshInstance3D with UVs (a body, a head, a rug); it shows a copy of the kit's
##    short fur at once, its own to tune, also in the editor.
## 2. Tune its length, density, comb and colours in Material Override, or pick another look there (a
##    copy of one of the kit's presets/materials/fur_*.tres, saved as your own). Give the parent's own
##    material the fur's root colour: it is the skin between the strands.
## 3. Run: it moves, bends and animates with its parent.
## The copies are made from the parent's mesh each time it loads (not saved) and again when that mesh
## changes; one draw call for all of them, in every renderer. Blend shapes are not copied. The copies
## cast no shadow (the parent does).

## The fur material it shows until you pick one in Material Override.
const DEFAULT_FUR := "res://addons/hair_kit/presets/materials/fur_short.tres"
# The fur's numbers that reach past the mesh: the strands' length, the comb and the sway.
const REACH: Array[StringName] = [&"length_m", &"comb", &"sway_m"]

## How many copies: more, finer and smoother fur, and more to draw (each a copy of every vertex).
@export_range(2, 64) var shells := 16:
	set(value):
		shells = clampi(value, 2, 64)
		rebuild()

var _source: Mesh
var _source_skin: Skin
var _source_skeleton := NodePath()
var _rebuild_queued := false
# The fur shader's own defaults for the numbers that reach past the mesh, read once per shader.
var _defaults := {}
var _defaults_of: Shader


func _ready() -> void:
	# A copy of the kit's fur, this node's own: tuning it never changes the preset.
	if material_override == null:
		material_override = (load(DEFAULT_FUR) as Material).duplicate()
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	rebuild()


func _notification(what: int) -> void:
	# Moved under another body (the first time in the tree, _ready makes them).
	if what == NOTIFICATION_ENTER_TREE and is_node_ready():
		rebuild()


func _process(_delta: float) -> void:
	var parent := get_parent() as MeshInstance3D
	if parent == null:
		return
	# The parent took another mesh, skin or skeleton (a mesh changed in place says so itself).
	if parent.mesh != _source or parent.skin != _source_skin or parent.skeleton != _source_skeleton:
		rebuild()
	else:
		_hold_the_tips()


## Makes the copies again from the parent's mesh (it runs by itself when the parent's mesh, skin or
## skeleton or `shells` change).
func rebuild() -> void:
	_rebuild_queued = false
	var parent := get_parent() as MeshInstance3D if is_inside_tree() else null
	var source := parent.mesh if parent != null else null
	if source != _source:
		if _source != null and _source.changed.is_connected(_queue_rebuild):
			_source.changed.disconnect(_queue_rebuild)
		if source != null:
			source.changed.connect(_queue_rebuild)
	_source = source
	_source_skin = parent.skin if parent != null else null
	_source_skeleton = parent.skeleton if parent != null else NodePath()
	set_process(parent != null)
	update_configuration_warnings()
	if _source == null:
		mesh = null
		return
	mesh = shell_mesh(_source, shells)
	transform = Transform3D.IDENTITY
	skin = parent.skin
	var bones := parent.get_node_or_null(parent.skeleton) if not parent.skeleton.is_empty() else null
	skeleton = get_path_to(bones) if bones != null else NodePath()
	_hold_the_tips()


# A mesh edited in place (a primitive's size, a reimport): once, after the edits of this frame.
func _queue_rebuild() -> void:
	if not _rebuild_queued:
		_rebuild_queued = true
		rebuild.call_deferred()


# The tips stand out of the mesh's bounds as far as the strands reach, comb and sway: keep it drawn
# while they show, as the fur's numbers are now.
func _hold_the_tips() -> void:
	var fur := material_override as ShaderMaterial
	var margin := 0.0
	if fur != null and fur.shader != null:
		if fur.shader != _defaults_of:
			_defaults_of = fur.shader
			for name: StringName in REACH:
				_defaults[name] = RenderingServer.shader_get_parameter_default(fur.shader.get_rid(), name)
		var reach: Variant = _parameter(fur, &"length_m")
		var comb: Variant = _parameter(fur, &"comb")
		var sway: Variant = _parameter(fur, &"sway_m")
		margin += absf(reach as float) if reach is float else 0.0
		margin += (comb as Vector3).length() if comb is Vector3 else 0.0
		margin += absf(sway as float) if sway is float else 0.0
	if extra_cull_margin != margin:
		extra_cull_margin = margin


## `source` drawn `count` times, each copy's UV2.x how far out it is (1/count to 1), its triangles,
## normals, tangents, UVs, colours and bones kept: what hair_fur_shell.gdshader draws.
static func shell_mesh(source: Mesh, count: int) -> ArrayMesh:
	var shelled := ArrayMesh.new()
	for surface in source.get_surface_count():
		# Triangles only (a primitive mesh always is; an ArrayMesh says).
		if (
			source is ArrayMesh
			and (source as ArrayMesh).surface_get_primitive_type(surface) != Mesh.PRIMITIVE_TRIANGLES
		):
			continue
		var arrays := source.surface_get_arrays(surface)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var size := vertices.size()
		var out := []
		out.resize(Mesh.ARRAY_MAX)
		for slot in [
			Mesh.ARRAY_VERTEX,
			Mesh.ARRAY_NORMAL,
			Mesh.ARRAY_TANGENT,
			Mesh.ARRAY_COLOR,
			Mesh.ARRAY_TEX_UV,
			Mesh.ARRAY_BONES,
			Mesh.ARRAY_WEIGHTS,
		]:
			if arrays[slot] != null:
				out[slot] = _repeated(arrays[slot], count)
		var away := PackedVector2Array()
		away.resize(size * count)
		for shell in count:
			var far := Vector2(float(shell + 1) / count, 0.0)
			for i in size:
				away[shell * size + i] = far
		out[Mesh.ARRAY_TEX_UV2] = away
		if arrays[Mesh.ARRAY_INDEX] != null:
			var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
			var all := PackedInt32Array()
			all.resize(indices.size() * count)
			for shell in count:
				var at := shell * indices.size()
				for i in indices.size():
					all[at + i] = indices[i] + shell * size
			out[Mesh.ARRAY_INDEX] = all
		var flags := 0
		if arrays[Mesh.ARRAY_WEIGHTS] != null and (arrays[Mesh.ARRAY_WEIGHTS] as PackedFloat32Array).size() == size * 8:
			flags = Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS
		shelled.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out, [], {}, flags)
	return shelled


# `values` (a packed array) one after another `count` times (doubled, then the rest added).
static func _repeated(values: Variant, count: int) -> Variant:
	var copy: Variant = values
	var made := 1
	while made * 2 <= count:
		copy = copy + copy
		made *= 2
	while made < count:
		copy = copy + values
		made += 1
	return copy


# Whether every surface of `source` has UVs (a primitive always has).
static func _has_uvs(source: Mesh) -> bool:
	var arrays := source as ArrayMesh
	if arrays == null:
		return true
	for surface in arrays.get_surface_count():
		if (arrays.surface_get_format(surface) & Mesh.ARRAY_FORMAT_TEX_UV) == 0:
			return false
	return true


# A material's shader parameter, or the shader's default when it was never set.
func _parameter(material: ShaderMaterial, parameter: StringName) -> Variant:
	var value: Variant = material.get_shader_parameter(parameter)
	return value if value != null else _defaults.get(parameter)


# The copies are made again on load, their margin from the fur's numbers, and they cast no shadow:
# not saved, nor edited by hand.
func _validate_property(property: Dictionary) -> void:
	if property["name"] in ["mesh", "skin", "skeleton", "extra_cull_margin", "cast_shadow"]:
		property["usage"] = PROPERTY_USAGE_NONE


func _get_configuration_warnings() -> PackedStringArray:
	var parent := get_parent() as MeshInstance3D
	if parent == null:
		return PackedStringArray(["Put it under the MeshInstance3D the fur grows on."])
	if parent.mesh == null:
		return PackedStringArray(["Its parent has no mesh yet."])
	if not _has_uvs(parent.mesh):
		return PackedStringArray(["Its parent's mesh has no UVs: the fur grows along them (unwrap it)."])
	if not (material_override is ShaderMaterial):
		return PackedStringArray(["Material Override: a fur material (presets/materials/fur_*.tres)."])
	return PackedStringArray()
