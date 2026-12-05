@tool
extends Node3D

## GrassKit's wind on props: a grove of trees and bushes drawn in MultiMeshes (one per part), each
## instance carrying its kind's GrassSway, so a tree's trunk and crown, two materials, bend as one;
## and a lone tree drawn on its own, whose materials are listed in the trees' GrassSway (`materials`),
## so the same numbers move it. It builds them in the editor too, and again when a GrassSway changes
## or with Rebuild, so the sway shows without running the game. The meshes are made here with their
## foot at the origin: the sway bends a model from its foot. Its children are all generated (none
## is saved with the scene).

## How the trees move: their trunk and crown share it (the lone tree's materials are in its list).
@export var tree_sway: GrassSway:
	set(value):
		_watch(tree_sway, value)
		tree_sway = value
## How the bushes move.
@export var bush_sway: GrassSway:
	set(value):
		_watch(bush_sway, value)
		bush_sway = value
@export var trunk_material: ShaderMaterial
@export var crown_material: ShaderMaterial
@export var bush_material: ShaderMaterial
## The lone tree's materials: tree_sway writes its numbers to them (they are in its `materials`).
@export var lone_trunk_material: ShaderMaterial
@export var lone_crown_material: ShaderMaterial
@export_range(0, 400, 1) var trees := 24
@export_range(0, 800, 1) var bushes := 60
## Half size of the square they stand in (m).
@export_range(1.0, 200.0, 0.5, "suffix:m") var half_size_m := 14.0
## Where they stand: the same seed, the same grove.
@export var layout_seed := 7
## Builds the grove again (after changing a count, a material or the seed).
@export_tool_button("Rebuild", "Reload") var rebuild_button := rebuild


func _ready() -> void:
	_build()


## The grove again (after changing a number in the inspector).
func rebuild() -> void:
	_build()


func _build() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	var trunk := _foot_at_origin(_cylinder(0.12, 0.2, 2.2), 1.1)
	var crown := _foot_at_origin(_sphere(1.1, 2.0), 2.6)
	var bush := _foot_at_origin(_sphere(0.6, 0.8), 0.4)
	var layout := RandomNumberGenerator.new()
	layout.seed = layout_seed
	var tree_spots := _spots(trees, layout)
	_draw(trunk, trunk_material, tree_spots, tree_sway)
	_draw(crown, crown_material, tree_spots, tree_sway)
	_draw(bush, bush_material, _spots(bushes, layout), bush_sway)
	var lone := Node3D.new()
	lone.name = "LoneTree"
	lone.position = Vector3(0.0, 0.0, 6.0)
	lone.scale = Vector3.ONE * 1.3
	for part: Array in [[trunk, lone_trunk_material], [crown, lone_crown_material]]:
		var model := MeshInstance3D.new()
		model.mesh = part[0]
		model.material_override = part[1]
		lone.add_child(model)
	add_child(lone)


func _draw(mesh: Mesh, material: Material, spots: Array[Transform3D], sway: GrassSway) -> void:
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	GrassSway.prepare(multimesh)
	multimesh.mesh = mesh
	multimesh.instance_count = spots.size()
	for i in spots.size():
		multimesh.set_instance_transform(i, spots[i])
		if sway != null:
			sway.write_to(multimesh, i)
	var batch := MultiMeshInstance3D.new()
	batch.multimesh = multimesh
	batch.material_override = material
	add_child(batch)


func _spots(count: int, layout: RandomNumberGenerator) -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	for i in count:
		var at := Vector3(
			layout.randf_range(-half_size_m, half_size_m), 0.0, layout.randf_range(-half_size_m, half_size_m)
		)
		var turn := Basis(Vector3.UP, layout.randf() * TAU).scaled(Vector3.ONE * layout.randf_range(0.8, 1.25))
		out.append(Transform3D(turn, at))
	return out


## Rebuilds when a sway changes in the inspector (once it is in the tree).
func _watch(old: GrassSway, new: GrassSway) -> void:
	if old != null and old.changed.is_connected(_on_sway_changed):
		old.changed.disconnect(_on_sway_changed)
	if new != null and not new.changed.is_connected(_on_sway_changed):
		new.changed.connect(_on_sway_changed)


func _on_sway_changed() -> void:
	if is_inside_tree():
		_build()


static func _cylinder(top_m: float, bottom_m: float, height_m: float) -> CylinderMesh:
	var cylinder := CylinderMesh.new()
	cylinder.top_radius = top_m
	cylinder.bottom_radius = bottom_m
	cylinder.height = height_m
	cylinder.radial_segments = 8
	cylinder.rings = 3
	return cylinder


static func _sphere(radius_m: float, height_m: float) -> SphereMesh:
	var sphere := SphereMesh.new()
	sphere.radius = radius_m
	sphere.height = height_m
	sphere.radial_segments = 12
	sphere.rings = 6
	return sphere


## `mesh` raised by `lift_m`, as its own mesh: its foot (or the trunk's) at the origin.
static func _foot_at_origin(mesh: PrimitiveMesh, lift_m: float) -> ArrayMesh:
	var arrays := mesh.get_mesh_arrays()
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	for i in vertices.size():
		vertices[i].y += lift_m
	arrays[Mesh.ARRAY_VERTEX] = vertices
	var raised := ArrayMesh.new()
	raised.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return raised
