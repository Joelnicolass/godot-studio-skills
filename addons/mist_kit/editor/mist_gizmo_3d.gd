@tool
extends EditorNode3DGizmoPlugin

## Editor only, in the 3D view:
## - a MistField3D: its window over the ground it read, how high the mist reaches, and its mask's
##   area.
## - a MistBanks3D: how high it climbs over that ground.
## - a MistStirrer3D: how far its effect reaches, as a circle.

## Points on a stirrer's circle.
const CIRCLE_POINTS := 40
## Points along each side of a field's patch.
const SIDE_POINTS := 32


func _init() -> void:
	create_material("ground", Color(0.79, 0.84, 0.89), false, true)
	create_material("top", Color(0.79, 0.84, 0.89, 0.45), false, true)
	create_material("stirrer", Color(0.55, 0.85, 1.0), false, true)
	create_material("mask", Color(0.95, 0.75, 0.4), false, true)


func _get_gizmo_name() -> String:
	return "MistKit"


func _has_gizmo(node: Node3D) -> bool:
	return node is MistField3D or node is MistStirrer3D or node is MistBanks3D


func _redraw(gizmo: EditorNode3DGizmo) -> void:
	gizmo.clear()
	var node := gizmo.get_node_3d()
	if node is MistStirrer3D:
		var stirrer := node as MistStirrer3D
		var radius := stirrer.effect.radius if stirrer.effect != null else 0.0
		if radius > 0.0:
			gizmo.add_lines(circle_lines(radius), get_material("stirrer", gizmo))
		return
	if node is MistBanks3D:
		var under := node.get_parent() as MistField3D
		if under != null:
			gizmo.add_lines(patch_lines(under, (node as MistBanks3D).height)[1], get_material("top", gizmo))
		return
	var field := node as MistField3D
	var lines := patch_lines(field, field.height)
	gizmo.add_lines(lines[0], get_material("ground", gizmo))
	gizmo.add_lines(lines[1], get_material("top", gizmo))
	if field.mask != null:
		gizmo.add_lines(area_lines(field.mask.area), get_material("mask", gizmo))


## [the patch's edge on the ground, its edge `height` over it and the corners] of `field`, in its own
## space.
static func patch_lines(field: MistField3D, height: float) -> Array[PackedVector3Array]:
	var ground := PackedVector3Array()
	var top := PackedVector3Array()
	var patch := field.patch
	var corners: Array[Vector2] = [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1), Vector2(0, 0)]
	for side in 4:
		var a := corners[side]
		var b := corners[side + 1]
		for i in SIDE_POINTS:
			for end in 2:
				var at := patch.local_of(a.lerp(b, float(i + end) / SIDE_POINTS))
				at.y = patch.ground_at(at)
				ground.append(at)
				top.append(at + Vector3.UP * height)
	for corner in 4:
		var at := patch.local_of(corners[corner])
		at.y = patch.ground_at(at)
		top.append(at)
		top.append(at + Vector3.UP * height)
	return [ground, top]


## The edge of `area` (the field's space, x and z), on the field's plane.
static func area_lines(area: Rect2) -> PackedVector3Array:
	var out := PackedVector3Array()
	var corners: Array[Vector2] = [
		area.position, Vector2(area.end.x, area.position.y), area.end, Vector2(area.position.x, area.end.y), area.position
	]
	for side in 4:
		out.append(Vector3(corners[side].x, 0.0, corners[side].y))
		out.append(Vector3(corners[side + 1].x, 0.0, corners[side + 1].y))
	return out


## A circle of `radius` around the origin, flat on the ground.
static func circle_lines(radius: float) -> PackedVector3Array:
	var out := PackedVector3Array()
	for i in CIRCLE_POINTS:
		var a := TAU * i / CIRCLE_POINTS
		var b := TAU * (i + 1) / CIRCLE_POINTS
		out.append(Vector3(cos(a), 0.0, sin(a)) * radius)
		out.append(Vector3(cos(b), 0.0, sin(b)) * radius)
	return out
