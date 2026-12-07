@tool
class_name GrassCrown
extends RefCounted

## A tree's crown made of cards of leaves, lit as one volume: each card's normal turns toward a
## ball around the crown (`crown_soften`), so the whole crown has one lit side and one shaded side,
## and the leaves deep inside are darker and cooler than the ones at the rim (`crown_inner`,
## `crown_outer`). The crown lives on the leaves' material (`sway_leaves.gdshader`, or the game's
## own shader with `wind/grass_crown.gdshaderinc`) as a box in the model's space, `crown_center`
## and `crown_size`, which the ball fills. This measures that box from the leaves themselves:
## - in the editor: select the tree (its mesh, the tree's instance, a .glb or a scene, or a node that
##   holds trees) and press «Fit crown» on top of the inspector;
## - from code (a grove built in code, an import script): `GrassCrown.fit_node(tree)`, or
##   `GrassCrown.fit(material, mesh)`.
## The crown is the model's: one leaf material per tree model, and every instance drawn with it
## (a MultiMesh, any place, any scale) gets it. No custom data, no uniform per instance.

## The material's uniforms.
const CENTER := &"crown_center"
const SIZE := &"crown_size"


## True when `material` can draw a crown: a ShaderMaterial whose shader has the crown's uniforms.
static func is_crown(material: Material) -> bool:
	var shader_material := material as ShaderMaterial
	if shader_material == null or shader_material.shader == null:
		return false
	for uniform: Dictionary in shader_material.shader.get_shader_uniform_list():
		if uniform.get("name") == String(SIZE):
			return true
	return false


## The box of `mesh` in its own space: the vertices of surface `surface`, or of every surface (-1).
## An empty box when there is nothing to measure.
static func measure(mesh: Mesh, surface := -1) -> AABB:
	var box := AABB()
	if mesh == null:
		return box
	# The whole mesh: its own box, without reading its vertices back (unless a custom box stands in
	# for it).
	var custom: Variant = mesh.get(&"custom_aabb")
	var custom_set := custom is AABB and (custom as AABB).has_volume()
	if (surface < 0 or (surface == 0 and mesh.get_surface_count() == 1)) and not custom_set:
		return mesh.get_aabb()
	var first := true
	for index in mesh.get_surface_count():
		if surface >= 0 and index != surface:
			continue
		var vertices: PackedVector3Array = mesh.surface_get_arrays(index)[Mesh.ARRAY_VERTEX]
		for vertex in vertices:
			if first:
				box = AABB(vertex, Vector3.ZERO)
				first = false
			else:
				box = box.expand(vertex)
	return box


## Writes the box of `mesh` (surface `surface`, or the whole mesh) to `material` as its crown, and
## returns the crown it wrote.
static func fit(material: ShaderMaterial, mesh: Mesh, surface := -1) -> AABB:
	var crown := as_crown(measure(mesh, surface))
	write(material, crown)
	return crown


## Writes `box` (in the model's space) to `material` as its crown (`as_crown`). An empty box takes
## the crown away: each card is lit on its own again.
static func write(material: ShaderMaterial, box: AABB) -> void:
	if material == null:
		return
	var crown := as_crown(box)
	material.set_shader_parameter(CENTER, crown.get_center())
	material.set_shader_parameter(SIZE, crown.size)


## `box` as a crown: a flat box (leaves all in one plane) gets the depth of its thinnest other side
## around the same centre, so it still has a ball. An empty box stays empty.
static func as_crown(box: AABB) -> AABB:
	var size := box.abs().size
	var thinnest := INF
	for axis in 3:
		if size[axis] > 0.0:
			thinnest = minf(thinnest, size[axis])
	if thinnest == INF:
		return AABB(box.get_center(), Vector3.ZERO)
	for axis in 3:
		if size[axis] <= 0.0:
			size[axis] = thinnest
	return AABB(box.get_center() - size * 0.5, size)


## The crown `material` has, as a box in the model's space: an empty box when it has none (as the
## shader sees it: no size on some axis).
static func box_of(material: Material) -> AABB:
	if not is_crown(material):
		return AABB()
	var shader_material := material as ShaderMaterial
	var size: Variant = shader_material.get_shader_parameter(SIZE)
	var center: Variant = shader_material.get_shader_parameter(CENTER)
	# A uniform never set reads null: its default, no crown.
	if not size is Vector3 or minf((size as Vector3).x, minf((size as Vector3).y, (size as Vector3).z)) <= 0.0:
		return AABB()
	var center_m: Vector3 = center if center is Vector3 else Vector3.ZERO
	return AABB(center_m - size * 0.5, size)


## The crown materials `node` draws with (a MeshInstance3D: its material_override, a surface's
## override or the mesh's own material; a MultiMeshInstance3D: its material_override or its mesh's
## materials), each with the surfaces it draws: {material: [surface, ...]}.
static func materials_of(node: GeometryInstance3D) -> Dictionary[ShaderMaterial, PackedInt32Array]:
	return _materials_of(node, {})


## The mesh `node` draws: a MeshInstance3D's, or a MultiMeshInstance3D's multimesh's. Null for any
## other node.
static func mesh_of(node: Node) -> Mesh:
	if node is MeshInstance3D:
		return (node as MeshInstance3D).mesh
	if node is MultiMeshInstance3D and (node as MultiMeshInstance3D).multimesh != null:
		return (node as MultiMeshInstance3D).multimesh.mesh
	return null


## `node` and every node below it that draws leaves with a crown material (MeshInstance3D,
## MultiMeshInstance3D), in tree order; the first `at_most` of them (0: all).
static func crown_nodes(node: Node, at_most := 0) -> Array[GeometryInstance3D]:
	var found: Array[GeometryInstance3D] = []
	var shaders := {}
	var stack: Array[Node] = [node]
	while not stack.is_empty():
		var next: Node = stack.pop_back()
		var geometry := next as GeometryInstance3D
		if geometry != null and not _materials_of(geometry, shaders).is_empty():
			found.append(geometry)
			if found.size() == at_most:
				break
		var children := next.get_children()
		children.reverse()
		stack.append_array(children)
	return found


## The crown each crown material under `node` (the node itself and every node below it) should
## have: the box of the leaves drawn with it, every surface together, in their model's space.
## {material: box}. Leaves of one material in several meshes that stand in one place (a tree split
## into a few objects) make one crown together. A material whose leaves need different crowns (two
## tree models that share one leaf material) is left out: see `shared_materials`.
static func measure_node(node: Node) -> Dictionary[ShaderMaterial, AABB]:
	var boxes: Dictionary[ShaderMaterial, AABB] = {}
	var needs := _needs(node)
	for material: ShaderMaterial in needs:
		var crowns: Array = needs[material]
		if crowns.size() == 1:
			boxes[material] = crowns[0]
	return boxes


## The crown materials under `node` whose leaves need different crowns: leaves of different models
## (meshes of different boxes, standing in different places) drawn with one material. The crown
## lives on the material, so each model needs a leaf material of its own; `measure_node` and
## `fit_node` leave these out.
static func shared_materials(node: Node) -> Array[ShaderMaterial]:
	var shared: Array[ShaderMaterial] = []
	var needs := _needs(node)
	for material: ShaderMaterial in needs:
		if (needs[material] as Array).size() > 1:
			shared.append(material)
	return shared


## Every crown material under `node` fitted to the leaves drawn with it (`measure_node`). Returns
## how many.
static func fit_node(node: Node) -> int:
	var boxes := measure_node(node)
	for material in boxes:
		write(material, boxes[material])
	return boxes.size()


# `shaders` remembers which shaders have a crown, so a forest of one tree reads each shader's
# uniforms once.
static func _materials_of(
	node: GeometryInstance3D, shaders: Dictionary
) -> Dictionary[ShaderMaterial, PackedInt32Array]:
	var found: Dictionary[ShaderMaterial, PackedInt32Array] = {}
	var mesh := mesh_of(node)
	if mesh == null:
		return found
	for surface in mesh.get_surface_count():
		var material: Material
		if node is MeshInstance3D:
			material = (node as MeshInstance3D).get_active_material(surface)
		else:
			material = node.material_override if node.material_override != null else mesh.surface_get_material(surface)
		var shader_material := material as ShaderMaterial
		if shader_material == null or shader_material.shader == null:
			continue
		if not shaders.has(shader_material.shader):
			shaders[shader_material.shader] = is_crown(shader_material)
		if shaders[shader_material.shader]:
			var surfaces: PackedInt32Array = found.get(shader_material, PackedInt32Array())
			surfaces.append(surface)
			found[shader_material] = surfaces
	return found


# The different crowns each crown material under `root` is asked for: {material: [box, ...]}. The
# leaves of a material that stand in one place (the same transform in the world) are one crown
# together, in their shared model space; each place asks for that crown.
static func _needs(root: Node) -> Dictionary:
	var shaders := {}
	var measured := {}
	# {material: {place: box}}
	var places := {}
	var stack: Array = [[root, _world_of(root)]]
	while not stack.is_empty():
		var item: Array = stack.pop_back()
		var node: Node = item[0]
		var frame: Transform3D = item[1]
		var geometry := node as GeometryInstance3D
		if geometry != null:
			var mesh := mesh_of(geometry)
			var drawn := _materials_of(geometry, shaders)
			for material: ShaderMaterial in drawn:
				var key := "%d %s" % [mesh.get_instance_id(), drawn[material]]
				if not measured.has(key):
					var box := AABB()
					if drawn[material].size() == mesh.get_surface_count():
						box = measure(mesh)
					else:
						var first := true
						for surface in drawn[material]:
							var part := measure(mesh, surface)
							box = part if first else box.merge(part)
							first = false
					measured[key] = box
				var at: Dictionary = places.get_or_add(material, {})
				var place := _place(frame)
				at[place] = (at[place] as AABB).merge(measured[key]) if at.has(place) else measured[key]
		for child in node.get_children():
			var child_frame := frame
			if child is Node3D:
				var child_3d := child as Node3D
				var parent_frame := frame if node is Node3D and not child_3d.top_level else Transform3D.IDENTITY
				child_frame = parent_frame * child_3d.transform
			stack.append([child, child_frame])
	var needs := {}
	for material: ShaderMaterial in places:
		var crowns: Array[AABB] = []
		for box: AABB in (places[material] as Dictionary).values():
			if not crowns.any(func(other: AABB) -> bool: return other.is_equal_approx(box)):
				crowns.append(box)
		needs[material] = crowns
	return needs


# Where `node` stands in the world, from its transforms and its parents' (inside the scene tree or
# not): a top_level node, or one under a node that is not 3D, stands where its own transform says.
static func _world_of(node: Node) -> Transform3D:
	var frame := Transform3D.IDENTITY
	var at := node
	while at is Node3D:
		frame = (at as Node3D).transform * frame
		if (at as Node3D).top_level:
			break
		at = at.get_parent()
	return frame


# A transform as a key, to the millimetre and the thousandth (+ 0.0 makes -0 read as 0).
static func _place(frame: Transform3D) -> String:
	var parts := PackedStringArray()
	for v: Vector3 in [frame.basis.x, frame.basis.y, frame.basis.z, frame.origin]:
		var snapped := v.snappedf(0.001)
		parts.append("%.3f,%.3f,%.3f" % [snapped.x + 0.0, snapped.y + 0.0, snapped.z + 0.0])
	return " ".join(parts)
