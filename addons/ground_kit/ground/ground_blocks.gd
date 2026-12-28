class_name GroundBlocks
extends RefCounted

## The mesh of a `SoftGround3D`: a square of fine cells around the camera and rings around it, each one with cells
## twice as big as the one inside. It is cut in blocks, so only the ones in view are drawn.

## Blocks along a side of the square and of each ring.
const SIDE := 4
## Up to this ring no vertex slides over the ground when the mesh moves. The ones outside are too far to notice it.
const LAST_STILL := 4
## Up to this ring the ground casts shadows.
const LAST_SHADOW := 4


## How many rings of `cells` cells per side, the first ones of `cell_m`, reach `reach_m` from the center.
static func ring_count(cells: int, cell_m: float, reach_m: float) -> int:
	return maxi(1, ceili(log(reach_m * 2.0 / (cells * cell_m)) / log(2.0)) + 1)


## The blocks for `rings` rings, to add under a node that follows the camera in steps of `step_m`. `lowest` and
## `highest` are the limits of the ground, in meters.
static func make(
	cells: int, cell_m: float, rings: int, lowest: float, highest: float, has_shadow: bool
) -> Array[MeshInstance3D]:
	var blocks: Array[MeshInstance3D] = []
	var meshes: Dictionary[Vector2i, ArrayMesh] = {}
	for y in SIDE:
		for x in SIDE:
			meshes[Vector2i(x, y)] = _mesh(cells, Vector2i(x, y))
	for ring in rings:
		var cell := cell_m * pow(2.0, ring)
		for place in meshes:
			var is_inside := place.x in [1, 2] and place.y in [1, 2]
			if ring > 0 and is_inside:
				continue
			var block := MeshInstance3D.new()
			block.mesh = meshes[place]
			block.scale = Vector3(cell, 1.0, cell)
			if not has_shadow or ring > LAST_SHADOW:
				block.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			block.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
			var box := meshes[place].get_aabb()
			box.position.y = lowest
			box.size.y = highest - lowest
			block.custom_aabb = box
			blocks.append(block)
	return blocks


## How far the mesh moves at a time.
static func step_m(cell_m: float, rings: int) -> float:
	return cell_m * pow(2.0, mini(rings - 1, LAST_STILL))


# One block, a meter per cell. A vertex in the middle of a side of the ring outside has no pair there: UV2 says where
# its two neighbors are, and the shader puts it between them, so no gap opens.
static func _mesh(cells: int, place: Vector2i) -> ArrayMesh:
	var wide := cells / SIDE
	var vertices := PackedVector3Array()
	var neighbors := PackedVector2Array()
	var indices := PackedInt32Array()
	for y in wide + 1:
		for x in wide + 1:
			var at := place * wide + Vector2i(x, y)
			vertices.append(Vector3(at.x - cells / 2, 0.0, at.y - cells / 2))
			var to_neighbor := Vector2.ZERO
			if (at.x == 0 or at.x == cells) and at.y % 2 == 1:
				to_neighbor.y = 1.0
			elif (at.y == 0 or at.y == cells) and at.x % 2 == 1:
				to_neighbor.x = 1.0
			neighbors.append(to_neighbor)
	for y in wide:
		for x in wide:
			var corner := y * (wide + 1) + x
			indices.append_array([corner, corner + 1, corner + wide + 1])
			indices.append_array([corner + 1, corner + wide + 2, corner + wide + 1])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_TEX_UV2] = neighbors
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh
