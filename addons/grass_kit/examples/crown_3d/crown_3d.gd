@tool
extends Node3D

## The same tree four times, each crown lit its own way: card by card, as it comes; as one ball
## (GrassCrown.fit_node, «Fit crown»); clump by clump (GrassCrown.bake_node, «Bake crown»); and clump
## by clump with the light that goes through the leaves (sway_leaves_backlit.gdshader). Space: the sun
## high and in front, or low and behind the trees. The trees are built here, in the editor too; none is
## saved with the scene.

const LEAVES := preload("res://addons/grass_kit/wind/sway_leaves.gdshader")
const BACKLIT := preload("res://addons/grass_kit/wind/sway_leaves_backlit.gdshader")
const LEAF_TEXTURE := preload("res://addons/grass_kit/examples/wind_3d/leaves.png")
const GROVE := preload("res://addons/grass_kit/examples/wind_3d/grove.gd")
const NAMES: Array[String] = ["Card by card", "One ball", "By clumps", "By clumps, backlit"]
## Where the sun shines to, high and low.
const HIGH := Vector3(-0.8, -0.8, -0.5)
const LOW := Vector3(-0.6, -0.3, 0.8)

## The clumps of leaves of the crown, and how wide each one is (m).
@export_range(1, 60) var clumps := 22
@export_range(0.5, 3.0, 0.1, "suffix:m") var clump_m := 1.5
## Room between two trees (m).
@export_range(4.0, 12.0, 0.5, "suffix:m") var apart_m := 6.5

## The sun behind the trees.
var backlight := false:
	set(value):
		backlight = value
		sun.basis = Basis.looking_at(LOW if value else HIGH)

@onready var sun: DirectionalLight3D = %Sun


func _ready() -> void:
	var middles := _clump_middles()
	var crown := _crown(middles)
	for i in NAMES.size():
		var tree := _tree(crown, middles, BACKLIT if i == 3 else LEAVES)
		tree.position.x = (i - (NAMES.size() - 1) * 0.5) * apart_m
		add_child(tree)
		if i == 1:
			GrassCrown.fit_node(tree)
		elif i >= 2:
			GrassCrown.bake_node(tree, clump_m)
		var label := Label3D.new()
		label.text = NAMES[i]
		label.position = tree.position + Vector3(0.0, 7.2, 0.0)
		label.pixel_size = 0.012
		add_child(label)
	backlight = false


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_accept"):
		backlight = not backlight


## The middles of the clumps: around a ball, evenly, a little out of place.
func _clump_middles() -> PackedVector3Array:
	var places := RandomNumberGenerator.new()
	places.seed = 3
	var middles := PackedVector3Array()
	for i in clumps:
		var height := 1.0 - 1.7 * (i + 0.5) / clumps
		var turn := i * PI * (3.0 - sqrt(5.0))
		var toward := Vector3(cos(turn), 0.0, sin(turn)) * sqrt(1.0 - height * height) + Vector3.UP * height
		middles.append(Vector3(0.0, 4.4, 0.0) + toward * Vector3(2.2, 1.8, 2.2) * places.randf_range(0.75, 1.05))
	return middles


## A crown of cards of leaves around those middles, each card lit on its own, like one from a pack.
func _crown(middles: PackedVector3Array) -> ArrayMesh:
	var all := SurfaceTool.new()
	for i in middles.size():
		var size := Vector3(1.0, 0.75, 1.0) * clump_m * 0.8
		all.append_from(GROVE.card_crown(34, middles[i], size, 0.55, i), 0, Transform3D.IDENTITY)
	return all.commit()


func _tree(crown: Mesh, middles: PackedVector3Array, shader: Shader) -> Node3D:
	var tree := Node3D.new()
	var bark := StandardMaterial3D.new()
	bark.albedo_color = Color(0.3, 0.22, 0.16)
	_branch(tree, bark, Vector3.ZERO, Vector3(0.0, 3.6, 0.0), 0.2)
	for middle in middles:
		_branch(tree, bark, Vector3(0.0, minf(middle.y - 1.2, 3.5), 0.0), middle, 0.06)
	var leaves := ShaderMaterial.new()
	leaves.shader = shader
	leaves.set_shader_parameter(&"albedo_texture", LEAF_TEXTURE)
	leaves.set_shader_parameter(&"tint", Color(0.8, 0.9, 0.75))
	var model := MeshInstance3D.new()
	model.mesh = crown
	model.material_override = leaves
	tree.add_child(model)
	return tree


func _branch(tree: Node3D, bark: Material, from: Vector3, to: Vector3, radius_m: float) -> void:
	var wood := CylinderMesh.new()
	wood.bottom_radius = radius_m
	wood.top_radius = radius_m * 0.5
	wood.height = from.distance_to(to)
	wood.radial_segments = 8
	wood.rings = 1
	wood.material = bark
	var model := MeshInstance3D.new()
	model.mesh = wood
	model.transform = Transform3D(Basis(Quaternion(Vector3.UP, (to - from).normalized())), (from + to) * 0.5)
	tree.add_child(model)
