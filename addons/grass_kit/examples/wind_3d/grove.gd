@tool
extends Node3D

## GrassKit's wind on props: a grove of trees and bushes drawn in MultiMeshes (one per part), each
## instance carrying its kind's GrassSway, so a tree's trunk and crown, two materials, bend as one;
## and a lone tree drawn on its own, whose materials are listed in the trees' GrassSway (`materials`),
## so the same numbers move it. The trees' crowns are cards of leaves, lit as one volume: built
## here, so their crown is fitted here too (GrassCrown.fit on each crown material; a tree in a scene
## gets it from «Fit crown» in the inspector). It builds them in the editor too, and again when a
## GrassSway changes or with Rebuild, so the sway shows without running the game. The meshes are made
## here with their foot at the origin: the sway bends a model from its foot. Its children are all
## generated (none is saved with the scene).

## The trees' crown: cards of leaves around this centre, filling a ball of this size (m).
const CROWN_CENTER := Vector3(0.0, 2.75, 0.0)
const CROWN_SIZE := Vector3(2.4, 2.0, 2.4)
const CROWN_CARDS := 110
const CARD_M := 0.85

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
## Each crown of cards lit as one volume (its material's crown fitted to the cards); off, each card
## catches the light on its own.
@export var crowns := true:
	set(value):
		crowns = value
		_fit_crowns()
@export_range(0, 400, 1) var trees := 24
@export_range(0, 800, 1) var bushes := 60
## Half size of the square they stand in (m).
@export_range(1.0, 200.0, 0.5, "suffix:m") var half_size_m := 14.0
## Where they stand: the same seed, the same grove.
@export var layout_seed := 7
## Builds the grove again (after changing a count, a material or the seed).
@export_tool_button("Rebuild", "Reload") var rebuild_button := rebuild

var _crown_mesh: Mesh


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
	var crown := card_crown(CROWN_CARDS, CROWN_CENTER, CROWN_SIZE, CARD_M, layout_seed)
	_crown_mesh = crown
	_fit_crowns()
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


## Each crown material gets the crown of the cards (or none, with `crowns` off).
func _fit_crowns() -> void:
	for material in [crown_material, lone_crown_material]:
		if material == null or _crown_mesh == null:
			continue
		if crowns:
			GrassCrown.fit(material, _crown_mesh)
		else:
			GrassCrown.write(material, AABB())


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


## A crown of `cards` cards of leaves (`card_m` wide), spread through a ball of `size` around
## `center`, more of them toward its rim, each turned its own way: like the crown of a tree from a
## pack, which lights card by card until its material gets a crown.
static func card_crown(cards: int, center: Vector3, size: Vector3, card_m: float, pattern: int) -> ArrayMesh:
	var spread := RandomNumberGenerator.new()
	spread.seed = pattern
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	for _card in cards:
		var toward := Vector3(spread.randfn(), spread.randfn(), spread.randfn()).normalized()
		var at := center + toward * lerpf(0.3, 1.0, sqrt(spread.randf())) * size * 0.5
		var facing := Vector3(spread.randfn(), spread.randfn(), spread.randfn()).normalized()
		var up := Vector3.UP if absf(facing.y) < 0.95 else Vector3.RIGHT
		var right := up.cross(facing).normalized()
		var top := facing.cross(right)
		var turn := spread.randf() * TAU
		var half := card_m * 0.5 * spread.randf_range(0.8, 1.2)
		var x := (right * cos(turn) + top * sin(turn)) * half
		var y := (top * cos(turn) - right * sin(turn)) * half
		var first := vertices.size()
		# Seen from the side its normal points to, clockwise (Godot's front face): top left, top
		# right, bottom right, bottom left.
		for corner: Array in [
			[-1.0, 1.0, Vector2(0, 0)],
			[1.0, 1.0, Vector2(1, 0)],
			[1.0, -1.0, Vector2(1, 1)],
			[-1.0, -1.0, Vector2(0, 1)]
		]:
			vertices.append(at + x * float(corner[0]) + y * float(corner[1]))
			normals.append(facing)
			uvs.append(corner[2])
		indices.append_array([first, first + 1, first + 2, first, first + 2, first + 3])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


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
