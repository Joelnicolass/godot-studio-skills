@tool
class_name MeadowGround
extends StaticBody3D

## The meadow's ground: gentle hills from a noise, a flat spot in the middle for the clock, and a
## rim that rises toward the edges so the meadow sits in a shallow valley. It builds its mesh and
## its collider (a HeightMapShape3D, which GrassKit reads to bake its ground) when it enters the
## tree and whenever a number changes, in the editor too. Neither is saved: the same numbers give
## the same ground.

## Width and depth of the ground (m), centred on this node.
@export_range(20.0, 1000.0, 1.0, "suffix:m") var size_m := 260.0:
	set(value):
		size_m = value
		_rebuild()
## Distance between two rows of the mesh and the collider (m).
@export_range(0.25, 8.0, 0.05, "suffix:m") var step_m := 1.0:
	set(value):
		step_m = value
		_rebuild()
## How high the hills rise and fall (m).
@export_range(0.0, 30.0, 0.1, "suffix:m") var hill_height_m := 2.4:
	set(value):
		hill_height_m = value
		_rebuild()
## The size of a hill (m).
@export_range(5.0, 500.0, 1.0, "suffix:m") var hill_size_m := 70.0:
	set(value):
		hill_size_m = value
		_set_up_noise()
		_rebuild()
## Radius of the flat spot in the middle (m); the hills come back over twice as far.
@export_range(0.0, 50.0, 0.5, "suffix:m") var flat_radius_m := 9.0:
	set(value):
		flat_radius_m = value
		_rebuild()
## How much the ground rises at the edges (m).
@export_range(0.0, 60.0, 0.5, "suffix:m") var rim_m := 14.0:
	set(value):
		rim_m = value
		_rebuild()
@export var noise_seed := 7:
	set(value):
		noise_seed = value
		_set_up_noise()
		_rebuild()
@export var material: Material:
	set(value):
		material = value
		if _mesh_instance != null:
			_mesh_instance.material_override = material
## The mesh's render layers. Layer 2 is the ground's alone: GrassKit's «Bake ground colour» sees
## only it (the grass ground's `color_layers`), so no tree or clock goes under the grass.
@export_flags_3d_render var layers := 3:
	set(value):
		layers = value
		if _mesh_instance != null:
			_mesh_instance.layers = layers

var _noise := FastNoiseLite.new()
var _mesh_instance: MeshInstance3D
var _shape: CollisionShape3D


func _init() -> void:
	_set_up_noise()


func _ready() -> void:
	_rebuild()


## The ground's height (m) at a point of this node's plane: the same the mesh and the collider use,
## in the tree or out of it.
func height_at(x: float, z: float) -> float:
	var r := Vector2(x, z).length()
	var hills := _noise.get_noise_2d(x, z) * hill_height_m
	hills *= smoothstep(flat_radius_m, flat_radius_m * 2.0, r)
	var rim := smoothstep(size_m * 0.22, size_m * 0.5, r)
	return hills + rim * rim * rim_m


func _rebuild() -> void:
	if not is_inside_tree():
		return
	var cells := maxi(2, roundi(size_m / step_m))
	var step := size_m / cells
	var side := cells + 1
	var heights := PackedFloat32Array()
	heights.resize(side * side)
	for row in side:
		for col in side:
			heights[row * side + col] = height_at(-size_m * 0.5 + col * step, -size_m * 0.5 + row * step)
	_build_mesh(heights, side, step)
	_build_shape(heights, side, step)


func _set_up_noise() -> void:
	_noise.seed = noise_seed
	_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_noise.frequency = 1.0 / hill_size_m
	_noise.fractal_octaves = 3


func _build_mesh(heights: PackedFloat32Array, side: int, step: float) -> void:
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	vertices.resize(side * side)
	normals.resize(side * side)
	uvs.resize(side * side)
	for row in side:
		for col in side:
			var i := row * side + col
			var x := -size_m * 0.5 + col * step
			var z := -size_m * 0.5 + row * step
			vertices[i] = Vector3(x, heights[i], z)
			var left := heights[row * side + maxi(col - 1, 0)]
			var right := heights[row * side + mini(col + 1, side - 1)]
			var back := heights[maxi(row - 1, 0) * side + col]
			var front := heights[mini(row + 1, side - 1) * side + col]
			normals[i] = Vector3(left - right, 2.0 * step, back - front).normalized()
			uvs[i] = Vector2(x, z)
	var indices := PackedInt32Array()
	indices.resize((side - 1) * (side - 1) * 6)
	var at := 0
	for row in side - 1:
		for col in side - 1:
			var a := row * side + col
			var b := a + 1
			var c := a + side
			var d := c + 1
			indices[at] = a
			indices[at + 1] = b
			indices[at + 2] = c
			indices[at + 3] = b
			indices[at + 4] = d
			indices[at + 5] = c
			at += 6
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	if _mesh_instance == null:
		_mesh_instance = MeshInstance3D.new()
		_mesh_instance.name = "Mesh"
		add_child(_mesh_instance, false, INTERNAL_MODE_FRONT)
	_mesh_instance.mesh = mesh
	_mesh_instance.material_override = material
	_mesh_instance.layers = layers


func _build_shape(heights: PackedFloat32Array, side: int, step: float) -> void:
	var shape := HeightMapShape3D.new()
	shape.map_width = side
	shape.map_depth = side
	shape.map_data = heights
	if _shape == null:
		_shape = CollisionShape3D.new()
		_shape.name = "Shape"
		add_child(_shape, false, INTERNAL_MODE_FRONT)
	_shape.shape = shape
	# A HeightMapShape3D has one unit between samples: scale it to the step (y stays in metres).
	_shape.scale = Vector3(step, 1.0, step)
