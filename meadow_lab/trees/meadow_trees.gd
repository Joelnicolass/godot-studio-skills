@tool
class_name MeadowTrees
extends Node3D

## Many copies of one tree, drawn with MultiMeshes: one per square of ground (`cell_m`), so each
## square is culled on its own and takes its own level of detail, and a few hundred trees cost a
## few hundred draws. Godot makes the levels of detail when it imports a model (generate_lods) and
## picks one for a whole square from its nearest point: a small square fits each tree's distance.
## Beyond `far_from_m` from the camera a square draws `far_model` instead (a lighter trunk, half the
## cards). Nearer, the tree you see is `model` and its shadow is `far_model`'s, drawn for the shadow
## only: the sun's shadow draws every tree once or twice more, and half the cards hardly show in a
## shadow on the grass. Whatever draws `far_model` takes its coarser levels of detail sooner
## (`far_lod_bias`). Beyond `impostor_from_m` a square draws each tree as one card that turns to the
## camera (`impostor`, baked by tools/bake_impostors.gd), lit through its baked normals and bent by
## the wind like the tree. Squares farther than `shadow_reach_m` from this node cast no shadow.
## Built when the node enters the tree and whenever a value changes, in the editor too. Only
## `trees` is saved; the MultiMeshes are made again from it.

## The tree: a scene with a MeshInstance3D (the first one found is drawn, with its materials).
@export var model: PackedScene:
	set(value):
		model = value
		_rebuild()
## The same tree with fewer triangles, drawn beyond `far_from_m`. Empty: `model` at every distance.
@export var far_model: PackedScene:
	set(value):
		far_model = value
		_rebuild()
## The tree as one card, drawn beyond `impostor_from_m`; its wind, its cut and its light through the
## needles come from `model`'s leaves (the material with `backlight`). Empty: no cards.
@export var impostor: TreeImpostor:
	set(value):
		impostor = value
		_rebuild()
## From how far from the camera a square draws `impostor` (m). Keep it past `shadow_reach_m`: a card
## that cast a shadow would shade itself, flat through the middle of the crown.
@export_range(0.0, 2000.0, 1.0, "suffix:m") var impostor_from_m := 90.0:
	set(value):
		impostor_from_m = value
		_rebuild()
## Where each tree stands, in this node's space, with its turn and size.
@export var trees: Array[Transform3D] = []:
	set(value):
		trees = value
		_rebuild()
## The side of a square (m).
@export_range(5.0, 200.0, 1.0, "suffix:m") var cell_m := 16.0:
	set(value):
		cell_m = value
		_rebuild()
## From how far from the camera a square draws `far_model` (m).
@export_range(0.0, 1000.0, 1.0, "suffix:m") var far_from_m := 60.0:
	set(value):
		far_from_m = value
		_rebuild()
## How soon what draws `far_model` (the far squares and the nearer trees' shadow) takes its
## coarser levels of detail: GeometryInstance3D's lod_bias, 1 as Godot picks them, lower sooner.
@export_range(0.05, 1.0, 0.05) var far_lod_bias := 0.2:
	set(value):
		far_lod_bias = value
		_rebuild()
## Squares whose middle is farther than this from this node cast no shadow (m).
@export_range(0.0, 1000.0, 1.0, "suffix:m") var shadow_reach_m := 88.0:
	set(value):
		shadow_reach_m = value
		_rebuild()
## How the trees take part in global illumination (GeometryInstance3D's gi_mode). Static: SDFGI and
## baked GI build their light with them, and take each crown's cards for a solid wall. Disabled:
## they are left out of it and still lit by it.
@export var gi_mode := GeometryInstance3D.GI_MODE_STATIC:
	set(value):
		gi_mode = value
		for cell in _built:
			cell.gi_mode = value
## The trunk's radius at its foot, in the model's own size (each tree's scale grows it): what walks
## among the trees keeps out of it (`trunks()`).
@export_range(0.0, 2.0, 0.01, "suffix:m") var trunk_radius_m := 0.12

const CARD_SHADER := preload("res://trees/fir_impostor.gdshader")
# What the card takes from the tree's leaves.
const FROM_LEAVES: Array[StringName] = [
	&"sway_bend_m", &"sway_height_m", &"sway_wobble_m", &"sway_wobble_hz", &"max_lean",
	&"bend_from_color", &"alpha_cut", &"keep_far_needles", &"specular", &"shade_variation",
	&"tone_variation", &"backlight_color", &"backlight",
]

var _built: Array[MultiMeshInstance3D] = []


## Each tree's trunk in the world: its foot (x, z) and its radius (`trunk_radius_m` by its scale).
func trunks() -> Array[Vector3]:
	var out: Array[Vector3] = []
	for tree in trees:
		var at := global_transform * tree
		out.append(Vector3(at.origin.x, at.origin.z, trunk_radius_m * at.basis.x.length()))
	return out


func _ready() -> void:
	_rebuild()


func _rebuild() -> void:
	if not is_inside_tree():
		return
	for node in _built:
		node.queue_free()
	_built.clear()
	var near := _mesh_of(model)
	if near.is_empty():
		return
	var far := _mesh_of(far_model)
	var card := _card(near[0] as Mesh)
	var cells: Dictionary[Vector2i, Array] = {}
	for tree in trees:
		var key := Vector2i(floori(tree.origin.x / cell_m), floori(tree.origin.z / cell_m))
		if not cells.has(key):
			cells[key] = []
		cells[key].append(tree)
	for key in cells:
		var middle := Vector3((key.x + 0.5) * cell_m, 0.0, (key.y + 0.5) * cell_m)
		var shadow := Vector2(middle.x, middle.z).length() <= shadow_reach_m
		var on := GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if not card.is_empty():
			var cards := _cell(card, cells[key], middle, on)
			cards.visibility_range_begin = impostor_from_m
			cards.visibility_range_begin_margin = 4.0
		if far.is_empty():
			_until_cards(_cell(near, cells[key], middle, on), card)
			continue
		var near_cell := _cell(near, cells[key], middle, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
		near_cell.visibility_range_end = far_from_m
		near_cell.visibility_range_end_margin = 4.0
		if shadow:
			var near_shadow := _cell(far, cells[key], middle, GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY)
			near_shadow.visibility_range_end = far_from_m
			near_shadow.visibility_range_end_margin = 4.0
			near_shadow.lod_bias = far_lod_bias
		var far_cell := _cell(far, cells[key], middle, on)
		far_cell.visibility_range_begin = far_from_m
		far_cell.visibility_range_begin_margin = 4.0
		far_cell.lod_bias = far_lod_bias
		_until_cards(far_cell, card)


# Ends `cell` where the cards begin, if there are cards.
func _until_cards(cell: MultiMeshInstance3D, card: Array) -> void:
	if card.is_empty():
		return
	cell.visibility_range_end = impostor_from_m
	cell.visibility_range_end_margin = 4.0


# The card the trees are drawn with far away, with its material: [mesh, transform], or [] with no
# impostor. `near` is the tree's mesh, for its leaves' numbers.
func _card(near: Mesh) -> Array:
	if impostor == null or impostor.albedo == null or impostor.normal == null:
		return []
	var material := ShaderMaterial.new()
	material.shader = CARD_SHADER
	material.set_shader_parameter(&"albedo_atlas", impostor.albedo)
	material.set_shader_parameter(&"normal_atlas", impostor.normal)
	material.set_shader_parameter(&"frames", impostor.frames)
	for surface in near.get_surface_count():
		var leaves := near.surface_get_material(surface) as ShaderMaterial
		if leaves == null or leaves.shader == null \
				or RenderingServer.shader_get_parameter_default(leaves.shader.get_rid(), &"backlight") == null:
			continue
		for name in FROM_LEAVES:
			var value: Variant = leaves.get_shader_parameter(name)
			if value == null:
				value = RenderingServer.shader_get_parameter_default(leaves.shader.get_rid(), name)
			if value != null:
				material.set_shader_parameter(name, value)
		break
	var quad := QuadMesh.new()
	quad.size = impostor.size
	quad.center_offset = Vector3(0.0, impostor.bottom + impostor.size.y * 0.5, 0.0)
	quad.material = material
	# The card turns round the trunk and leans with the wind: a box with room for both.
	var reach := impostor.size.x * 0.5 + 1.0
	quad.custom_aabb = AABB(Vector3(-reach, impostor.bottom - 1.0, -reach),
		Vector3(reach * 2.0, impostor.size.y + 2.0, reach * 2.0))
	return [quad, Transform3D.IDENTITY]


# The mesh of a scene's first MeshInstance3D and where it sits in the scene: [mesh, transform].
func _mesh_of(scene: PackedScene) -> Array:
	if scene == null:
		return []
	var root := scene.instantiate()
	var found: Array = []
	var instances := root.find_children("*", "MeshInstance3D", true, false)
	if not instances.is_empty():
		var instance := instances[0] as MeshInstance3D
		var place := Transform3D.IDENTITY
		var node: Node = instance
		while node != root:
			place = (node as Node3D).transform * place
			node = node.get_parent()
		found = [instance.mesh, place]
	root.free()
	return found


func _cell(mesh: Array, cell_trees: Array, middle: Vector3,
		casting: GeometryInstance3D.ShadowCastingSetting) -> MultiMeshInstance3D:
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = mesh[0] as Mesh
	multimesh.instance_count = cell_trees.size()
	for i in cell_trees.size():
		var tree: Transform3D = cell_trees[i]
		tree.origin -= middle
		multimesh.set_instance_transform(i, tree * (mesh[1] as Transform3D))
	var cell := MultiMeshInstance3D.new()
	cell.multimesh = multimesh
	cell.position = middle
	cell.cast_shadow = casting
	cell.gi_mode = gi_mode
	add_child(cell, false, INTERNAL_MODE_FRONT)
	_built.append(cell)
	return cell
