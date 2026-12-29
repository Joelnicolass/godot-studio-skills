@tool
extends EditorNode3DGizmoPlugin

## Editor only: a ScreenWarp3D's size, three circles of `radius` metres, with a handle to drag it. Every drag is one
## step of the editor's history.

const SIDES := 48


func _init() -> void:
	create_material("size", Color(0.89, 0.53, 1.0))
	create_handle_material("handles")


func _get_gizmo_name() -> String:
	return "FilterKit"


func _has_gizmo(node: Node3D) -> bool:
	return node is ScreenWarp3D


func _redraw(gizmo: EditorNode3DGizmo) -> void:
	gizmo.clear()
	var warp := gizmo.get_node_3d() as ScreenWarp3D
	var to_local := _to_local(warp)
	var lines := PackedVector3Array()
	for turn: Basis in [Basis.IDENTITY, Basis(Vector3.RIGHT, PI / 2.0), Basis(Vector3.UP, PI / 2.0)]:
		for i in SIDES:
			for side: int in [i, i + 1]:
				var angle := TAU * side / SIDES
				lines.append(to_local * (turn * Vector3(cos(angle), sin(angle), 0.0) * warp.radius))
	gizmo.add_lines(lines, get_material("size", gizmo))
	gizmo.add_collision_segments(lines)
	var handle := PackedVector3Array([to_local * (Vector3.RIGHT * warp.radius)])
	gizmo.add_handles(handle, get_material("handles", gizmo), PackedInt32Array([0]))


func _get_handle_name(_gizmo: EditorNode3DGizmo, _id: int, _secondary: bool) -> String:
	return "Radius"


func _get_handle_value(gizmo: EditorNode3DGizmo, _id: int, _secondary: bool) -> Variant:
	return (gizmo.get_node_3d() as ScreenWarp3D).radius


func _set_handle(gizmo: EditorNode3DGizmo, _id: int, _secondary: bool, camera: Camera3D, at: Vector2) -> void:
	drag(gizmo.get_node_3d() as ScreenWarp3D, camera.project_ray_origin(at), camera.project_ray_normal(at))


func _commit_handle(gizmo: EditorNode3DGizmo, _id: int, _secondary: bool, restore: Variant, cancel: bool) -> void:
	var warp := gizmo.get_node_3d() as ScreenWarp3D
	if cancel:
		warp.radius = restore
		return
	var history := EditorInterface.get_editor_undo_redo()
	history.create_action("Drag %s's radius" % warp.name, UndoRedo.MERGE_DISABLE, warp)
	history.add_do_property(warp, &"radius", warp.radius)
	history.add_undo_property(warp, &"radius", restore)
	history.commit_action()


## The radius of `warp` dragged to where a ray (`from`, `dir`) passes nearest to the handle's line.
static func drag(warp: ScreenWarp3D, from: Vector3, dir: Vector3) -> void:
	var middle := warp.global_position
	var axis := warp.global_basis.orthonormalized().x
	var near := Geometry3D.get_closest_points_between_segments(
		middle, middle + axis * 4096.0, from, from + dir * 4096.0
	)
	warp.radius = maxf(snappedf(middle.distance_to(near[0]), 0.01), 0.01)


# The gizmo is drawn with the node's transform: this takes its scale away, as the radius is in metres.
static func _to_local(warp: ScreenWarp3D) -> Basis:
	return Basis.from_scale(warp.global_basis.get_scale()).inverse()
