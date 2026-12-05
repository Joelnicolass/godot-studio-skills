@tool
@icon("res://addons/jiggle_kit/icons/jiggle_sphere_3d.svg")
class_name JiggleSphere3D
extends Node3D

## A ball a Jiggle3D's soft thing never goes into: a head under a hat, a body under a belly, a
## shoulder under a ponytail. Its center is this node; list it in the Jiggle3D's `colliders`. A part
## that rests inside the ball (a hat's band around the head) may stay as deep as it rests, no deeper.
## "Fit to parent mesh" puts it over the MeshInstance3D it hangs from; make it a little bigger for a
## gap between the two.

## Radius (in this node's space: scaling the node scales the ball).
@export_range(0.001, 5.0, 0.001, "or_greater", "suffix:m") var radius_m := 0.25:
	set(value):
		radius_m = maxf(value, 0.001)
		update_gizmos()
## Puts the ball over the parent mesh's box: its center, and the mean of its half sizes as radius.
## One step of the editor's history.
@export_tool_button("Fit to parent mesh", "MeshInstance3D") var fit_button := _fit_in_editor


## The center in the world (where it is drawn this frame).
func world_center() -> Vector3:
	return get_global_transform_interpolated().origin


## The radius in the world (with the scale of this node and its parents).
func world_radius() -> float:
	return radius_m * mean_scale(get_global_transform_interpolated().basis)


## Puts the ball over [param mesh]'s box (center and mean half size), in the world. False when the
## mesh has nothing to measure.
func fit_to(mesh: MeshInstance3D) -> bool:
	var fit := fit_of(mesh)
	if fit.is_empty():
		return false
	global_position = fit[0]
	radius_m = float(fit[1]) / maxf(mean_scale(global_transform.basis), 0.0001)
	return true


## [param mesh]'s sphere in the world: [center, radius], or empty when it has no mesh.
static func fit_of(mesh: MeshInstance3D) -> Array:
	if mesh == null or mesh.mesh == null:
		return []
	var box := mesh.get_aabb()
	if box.size == Vector3.ZERO:
		return []
	var to_world := mesh.global_transform
	var radius := (box.size.x + box.size.y + box.size.z) / 6.0
	return [to_world * box.get_center(), radius * mean_scale(to_world.basis)]


## The mean length of [param basis]'s axes (its scale, if it is about the same on every axis).
static func mean_scale(basis: Basis) -> float:
	return (basis.x.length() + basis.y.length() + basis.z.length()) / 3.0


func _get_configuration_warnings() -> PackedStringArray:
	var out := PackedStringArray()
	if not get_parent() is Node3D:
		out.append("Put it under the node it stays with (the head, the body).")
	return out


func _fit_in_editor() -> void:
	var mesh := get_parent() as MeshInstance3D
	if mesh == null:
		push_warning("JiggleSphere3D: its parent is not a MeshInstance3D; set radius_m by hand.")
		return
	var before_position := position
	var before_radius := radius_m
	if not fit_to(mesh):
		return
	# Looked up by name: EditorInterface is not in an exported game.
	var editor := Engine.get_singleton(&"EditorInterface") if Engine.is_editor_hint() else null
	if editor == null:
		return
	var history: Object = editor.call(&"get_editor_undo_redo")
	history.call(&"create_action", "Fit JiggleSphere3D", UndoRedo.MERGE_DISABLE, self)
	history.call(&"add_do_property", self, &"position", position)
	history.call(&"add_do_property", self, &"radius_m", radius_m)
	history.call(&"add_undo_property", self, &"position", before_position)
	history.call(&"add_undo_property", self, &"radius_m", before_radius)
	history.call(&"commit_action", false)
