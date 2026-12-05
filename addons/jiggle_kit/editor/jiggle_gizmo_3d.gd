@tool
extends EditorNode3DGizmoPlugin

## Editor only, in the 3D view:
## - a Jiggle3D: its lattice, the box its particles span over the meshes, with a cross on each
##   particle; the held layer in orange, the rest in yellow.
## - a JiggleSphere3D: its ball, as three circles.

## Half the size of a particle's cross, as a share of the box's smallest side.
const CROSS := 0.06
## Points on each circle of a sphere.
const CIRCLE_POINTS := 48
# AABB.get_endpoint() corners joined by the box's 12 edges.
const _EDGES: Array[int] = [0, 1, 1, 3, 3, 2, 2, 0, 4, 5, 5, 7, 7, 6, 6, 4, 0, 4, 1, 5, 2, 6, 3, 7]


func _init() -> void:
	create_material("held", Color(1.0, 0.55, 0.15), false, true)
	create_material("soft", Color(0.89, 0.91, 0.31), false, true)
	create_material("sphere", Color(0.45, 0.8, 1.0), false, true)


func _get_gizmo_name() -> String:
	return "JiggleKit"


func _has_gizmo(node: Node3D) -> bool:
	return node is Jiggle3D or node is JiggleSphere3D


func _redraw(gizmo: EditorNode3DGizmo) -> void:
	gizmo.clear()
	var node := gizmo.get_node_3d()
	if node is JiggleSphere3D:
		var sphere := node as JiggleSphere3D
		gizmo.add_lines(sphere_lines(sphere.radius_m), get_material("sphere", gizmo))
		return
	var jiggle := node as Jiggle3D
	var lines := lattice_lines(jiggle)
	if not lines[0].is_empty():
		gizmo.add_lines(lines[0], get_material("held", gizmo))
	if not lines[1].is_empty():
		gizmo.add_lines(lines[1], get_material("soft", gizmo))


## [held lines, soft lines] of [param jiggle]'s lattice, in its own space: the box's edges and a
## cross on each particle. Empty when it has no mesh or its numbers don't fit.
static func lattice_lines(jiggle: Jiggle3D) -> Array[PackedVector3Array]:
	var held := PackedVector3Array()
	var soft := PackedVector3Array()
	var out: Array[PackedVector3Array] = [held, soft]
	var dims := jiggle.particles_per_axis
	if not JiggleLattice.dims_ok(dims) or not jiggle.is_inside_tree():
		return out
	var box := jiggle.rest_box()
	if box.size.x <= 0.0 or box.size.y <= 0.0 or box.size.z <= 0.0:
		return out
	var to_node := Transform3D(Jiggle3D.held_basis(jiggle.held_side), Vector3.ZERO)
	for edge in 12:
		var a := box.get_endpoint(_EDGES[edge * 2])
		var b := box.get_endpoint(_EDGES[edge * 2 + 1])
		var bottom := is_equal_approx(a.y, box.position.y) and is_equal_approx(b.y, box.position.y)
		var into := held if bottom else soft
		into.append(to_node * a)
		into.append(to_node * b)
	var arm := minf(box.size.x, minf(box.size.y, box.size.z)) * CROSS
	var cells := Vector3(dims - Vector3i.ONE)
	for z in dims.z:
		for y in dims.y:
			for x in dims.x:
				var p := box.position + box.size * (Vector3(x, y, z) / cells)
				var into := held if y == 0 else soft
				for axis: Vector3 in [Vector3.RIGHT, Vector3.UP, Vector3.BACK]:
					into.append(to_node * (p - axis * arm))
					into.append(to_node * (p + axis * arm))
	return out


## Three circles of radius [param radius] around the origin.
static func sphere_lines(radius: float) -> PackedVector3Array:
	var out := PackedVector3Array()
	for plane in 3:
		for i in CIRCLE_POINTS:
			for step in 2:
				var angle := TAU * float(i + step) / CIRCLE_POINTS
				var a := Vector2(cos(angle), sin(angle)) * radius
				match plane:
					0:
						out.append(Vector3(a.x, a.y, 0.0))
					1:
						out.append(Vector3(a.x, 0.0, a.y))
					_:
						out.append(Vector3(0.0, a.x, a.y))
	return out
