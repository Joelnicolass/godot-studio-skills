@tool
@icon("res://addons/filter_kit/icons/screen_warp_3d.svg")
class_name ScreenWarp3D
extends Node3D
## Something the picture warps around: hot air over a fire, a portal, a creature that should not be there. Put it in
## the middle of the thing, make `radius` its size and move `strength`. The ScreenFilter over each camera that sees it
## draws it, as the "Warp" group of its style says (bend, streaks and colours), over everything the camera sees there:
## what is in front of the thing too, and a wall that hides it. It shows, still, in the editor's 3D views.

## The most a filter draws at once (warps[8] in screen_filter.gdshader): the biggest and strongest in sight win.
const MOST := 8

static var _all: Array[ScreenWarp3D] = []

## The size of the thing, in metres (the node's scale does not change it): the picture warps from its rim outward, and
## little inside.
@export_range(0.01, 10.0, 0.01, "or_greater", "suffix:m") var radius := 0.5:
	set(value):
		radius = maxf(value, 0.0)
		update_gizmos()
## How much it warps: 1 is what the style says, and over 1 it pushes and smears the picture that many times farther. At
## 0 it costs nothing. It can be tweened.
@export_range(0.0, 1.0, 0.01, "or_greater") var strength := 1.0:
	set(value):
		strength = maxf(value, 0.0)


func _enter_tree() -> void:
	_all.append(self)


func _exit_tree() -> void:
	_all.erase(self)


## The warps that `camera` sees, for the shader: the middle in heights of the screen from its middle (down is
## positive), the radius in heights, and the strength. `reach` is the style's `warp_reach`: one whose air does not get
## to the screen is left out. As they are drawn: between two physics ticks, with physics interpolation.
static func seen_by(camera: Camera3D, reach := 1.0) -> PackedVector4Array:
	var seen: Array[Vector4] = []
	if not _all.is_empty():
		var eye := camera.get_global_transform_interpolated().orthonormalized()
		eye.origin += eye.basis.x * camera.h_offset + eye.basis.y * camera.v_offset
		var to_eye := eye.affine_inverse()
		var lens := camera.get_camera_projection()
		var screen := camera.get_viewport().get_visible_rect().size
		var half := Vector2(screen.x / screen.y, 1.0) * 0.5
		for warp in _all:
			if warp.strength <= 0.0 or warp.radius <= 0.0 or not warp.is_visible_in_tree():
				continue
			if warp.get_world_3d() != camera.get_world_3d():
				continue
			var at := to_eye * warp.get_global_transform_interpolated().origin
			if at.z >= 0.0:
				continue
			var on_screen := lens * Vector4(at.x, at.y, at.z, 1.0)
			var middle := Vector2(on_screen.x, -on_screen.y) / on_screen.w * half
			var size := warp.radius * lens.y.y * 0.5 / on_screen.w
			if (middle.abs() - half).max(Vector2.ZERO).length() >= size * (1.0 + reach):
				continue
			# A camera that goes through it: it fades from the rim to the middle, so it does not vanish at once.
			seen.append(Vector4(middle.x, middle.y, size, warp.strength * minf(-at.z / warp.radius, 1.0)))
		seen.sort_custom(func(a: Vector4, b: Vector4) -> bool: return a.w * a.z > b.w * b.z)
	return PackedVector4Array(seen.slice(0, MOST))


## Looks again at every warp's warning (a ScreenFilter calls it in the editor when its style changes).
static func refresh_warnings() -> void:
	for warp in _all:
		warp.update_configuration_warnings()


func _get_configuration_warnings() -> PackedStringArray:
	var root := get_tree().edited_scene_root if Engine.is_editor_hint() and is_inside_tree() else null
	if root == null:
		return []
	# By name: two scripts that name each other would never be freed. With no filter here it says nothing: a fire's
	# scene does not hold the level's filter.
	var filters := root.find_children("*", "ScreenFilter", true, false)
	for filter in filters:
		var style: FilterStyle = filter.call(&"drawn_style")
		if style != null and style.warps():
			return []
	if filters.is_empty():
		return []
	return ["No ScreenFilter of this scene warps: raise warp_bend or warp_smear in its style, or in its overrides."]
