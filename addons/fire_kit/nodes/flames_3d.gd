@tool
@icon("res://addons/fire_kit/icons/flames_3d.svg")
class_name Flames3D
extends Node3D
## Fire in the 3D world: a campfire, a ring that fills up, a drawing in flames, or whatever hangs from it burning. It is
## a small fluid of its own: the flames rise, turn with the air and stay behind when it moves. Add it, choose a `style`
## and a `shape`, and move `lit`, `strength` or `burning` from the game. The editor shows it burning. Put out, it costs
## nothing.

## Nothing of it is left, after `burning` went off or `strength` to 0.
signal went_out

enum Faces {
	## As the node is placed: for a ring in front of the camera, or a sign.
	FIXED,
	## It turns around its own up to face the camera: for anything that stands on the ground.
	UPRIGHT,
	## It always faces the camera, also from above.
	CAMERA,
}

const LOOK := preload("res://addons/fire_kit/shaders/fire_world.gdshader")
const CAMPFIRE := preload("res://addons/fire_kit/styles/campfire.tres")

## How it looks and moves (`addons/fire_kit/styles/`).
@export var style: FlameStyle = CAMPFIRE:
	set(value):
		if style != null and style.changed.is_connected(_restyle):
			style.changed.disconnect(_restyle)
		style = value
		if style != null:
			style.changed.connect(_restyle)
		_restyle()
		update_configuration_warnings()
## Whether it burns. Off, the flames die down on their own.
@export var burning := true:
	set(value):
		burning = value
		fluid.burning = value
		_wake()
## How much it burns: 0 nothing. It can be tweened.
@export_range(0.0, 1.0, 0.01, "or_greater") var strength := 1.0:
	set(value):
		strength = maxf(value, 0.0)
		fluid.strength = strength
		_wake()
## How far the fire has gone over its shape, from 0 to 1: a charge, a fuse, a body that catches. The way it goes is
## `catches`.
@export_range(0.0, 1.0, 0.001) var lit := 1.0:
	set(value):
		lit = clampf(value, 0.0, 1.0)
		fluid.write(&"lit", lit)
## About how tall the flames are, in metres. The whole fire grows with it: its swirls, its speed, its window.
@export_range(0.01, 20.0, 0.01, "or_greater", "suffix:m") var flame_height := 0.8:
	set(value):
		flame_height = maxf(value, 0.001)
		_reshape()

@export_group("Shape")
## What burns.
@export var shape := FlameFluid.Shape.LINE:
	set(value):
		shape = value
		_find_bodies()
		notify_property_list_changed()
		_reshape()
		update_configuration_warnings()
## How wide what burns is, in metres: the length of the line, across the ring, or the width of the drawing.
@export_range(0.01, 50.0, 0.01, "or_greater", "suffix:m") var width := 0.6:
	set(value):
		width = maxf(value, 0.001)
		_reshape()
## How thick the line or the ring is, in metres.
@export_range(0.001, 5.0, 0.001, "or_greater", "suffix:m") var thickness := 0.12:
	set(value):
		thickness = maxf(value, 0.0001)
		_reshape()
## The drawing: it burns where it is opaque, or, if nothing in it is transparent, where it is light. Its green can say
## when each place catches (see `catches`).
@export var image: Texture2D:
	set(value):
		image = value
		_show_image()
		_reshape()
		update_configuration_warnings()
## The bodies: every mesh in these nodes burns. None: the ones of the node this one hangs from.
@export var bodies: Array[Node3D] = []:
	set(value):
		bodies = value
		_find_bodies()
		update_configuration_warnings()
## Which way the fire goes over it as `lit` rises.
@export var catches := FlameFluid.Catches.BY_SHAPE:
	set(value):
		catches = value
		_reshape()
## How much the flames hide the drawing or the bodies they come from: 0, and they only burn around them.
@export_range(0.0, 1.0, 0.01) var covers := 0.35:
	set(value):
		covers = value
		_show(&"covers", covers if shape >= FlameFluid.Shape.IMAGE else 1.0)
## How it faces the camera.
@export var faces := Faces.UPRIGHT:
	set(value):
		faces = value
		_reshape()

@export_group("Not lit yet")
## How much burns what the fire has not reached yet, low and thin: 0 nothing.
@export_range(0.0, 1.0, 0.01) var unlit := 0.0:
	set(value):
		unlit = value
		fluid.write(&"unlit", unlit)
## How much of that is cut in pieces, and how much of what is lit.
@export_range(0.0, 1.0, 0.01) var unlit_gaps := 0.0
@export_range(0.0, 1.0, 0.01) var gaps := 0.0
## How many times a second the pieces are others.
@export_range(0.0, 60.0, 0.5) var gaps_per_second := 6.0

@export_group("Air")
## How much the flames stay behind when it moves: 1, where they were; 0, they go with it.
@export_range(0.0, 1.0, 0.01) var trails := 1.0
## The wind, in metres a second. The game sets it.
@export var wind := Vector3.ZERO

@export_group("Light")
## A light of the scene that this fire moves as it plays: its energy goes with the flames, and trembles.
@export var light: Light3D
## Its energy with the fire whole.
@export_range(0.0, 50.0, 0.01, "or_greater") var light_energy := 2.0

@export_group("Cost")
## How many pixels its textures have along their longer side.
@export_range(32, 1024, 8) var resolution := 256:
	set(value):
		resolution = clampi(value, 32, 1024)
		_reshape()
## How many times a second it moves on, at most once a frame.
@export_range(10.0, 120.0, 1.0) var steps_per_second := 60.0:
	set(value):
		steps_per_second = value
		fluid.hz = value
## How much room the flames have around, in the usual one: more, if a strong wind or a fast hand takes them farther and
## they are cut.
@export_range(0.5, 4.0, 0.05) var room := 1.0:
	set(value):
		room = value
		_reshape()
@export var preview_in_editor := true:
	set(value):
		preview_in_editor = value
		_wake()

## The fluid: `fluid.texture()` for a shader of yours, `fluid.glow()` for something else that trembles with it.
var fluid := FlameFluid.new()

var _look: ShaderMaterial
var _sheet: MeshInstance3D
# What it shows, from the node, in metres and with y down. And the same for the shape that burns.
var _window := Rect2()
var _box := Rect2()
var _was_at := Vector3.INF
var _cuts := 0.0
# The bodies, when they are what burns.
var _outline := FlameOutline.new()
var _seen: VisibleOnScreenNotifier3D


func _init() -> void:
	fluid.went_out.connect(_on_went_out)
	# So that it is told of the changes of the style it starts with.
	style = CAMPFIRE


func _ready() -> void:
	_find_bodies()
	_wake()


func _exit_tree() -> void:
	_unbuild()


func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED:
		_wake()


func _process(delta: float) -> void:
	if light != null and not Engine.is_editor_hint():
		light.light_energy = light_energy * fluid.glow()
	var seconds := fluid.advance(delta)
	if not fluid.is_alive():
		_unbuild()
		set_process(false)
		return
	if not _can_draw():
		_unbuild()
		return
	_build()
	_cuts = fmod(_cuts + delta * gaps_per_second, 1000.0)
	var camera := _camera()
	if camera == null:
		return
	if shape == FlameFluid.Shape.BODIES:
		var middle := _bodies_middle()
		_sheet.global_transform = _outline.look(camera, middle, _window.size.y, _outline.box().size.length() * 0.5)
		_seen.global_position = middle
	# In the editor a notifier never says that it is on the screen.
	if seconds > 0.0 and (Engine.is_editor_hint() or _seen.is_on_screen()):
		_step(seconds, camera)


## It burns `much` times more, all of it at once, and calms down in `seconds`: a charge that fills, a log that falls.
func flare(much := 1.0, seconds := 0.6) -> void:
	fluid.flare(much, seconds)


## Where the fire is getting now, in the world, as `lit` rises along a line or a ring: for sparks, or a sound.
func tip() -> Vector3:
	var at := Vector2.ZERO
	match shape:
		FlameFluid.Shape.LINE:
			at.x = (lit - 0.5) * width
		FlameFluid.Shape.RING:
			at = Vector2.UP.rotated(lit * TAU) * width * 0.5
	var plane := _plane(_camera())
	return global_position + plane.x * at.x - plane.y * at.y


func _validate_property(property: Dictionary) -> void:
	var is_line := shape == FlameFluid.Shape.LINE or shape == FlameFluid.Shape.RING
	var is_hidden := false
	match property["name"]:
		"image":
			is_hidden = shape != FlameFluid.Shape.IMAGE
		"bodies":
			is_hidden = shape != FlameFluid.Shape.BODIES
		"width", "faces":
			is_hidden = shape == FlameFluid.Shape.BODIES
		"thickness":
			is_hidden = not is_line
		"covers":
			is_hidden = is_line
	if is_hidden:
		property["usage"] = property["usage"] & ~PROPERTY_USAGE_EDITOR


func _get_configuration_warnings() -> PackedStringArray:
	var out := PackedStringArray()
	if style == null:
		out.append("No style: nothing is drawn. Drag one from addons/fire_kit/styles/ to style.")
	if shape == FlameFluid.Shape.IMAGE and image == null:
		out.append("No image: put in it the drawing that burns.")
	if shape == FlameFluid.Shape.BODIES and is_inside_tree() and _outline.is_empty():
		out.append("No mesh to burn: hang this node from what burns, or put it in bodies.")
	if catches == FlameFluid.Catches.FROM_IMAGE and shape != FlameFluid.Shape.IMAGE:
		out.append("Only a drawing says when each place catches: choose another way in catches.")
	return out


func _on_went_out() -> void:
	went_out.emit()


func _can_draw() -> bool:
	if style == null or not is_visible_in_tree() or DisplayServer.get_name() == "headless":
		return false
	return not Engine.is_editor_hint() or preview_in_editor


# The one that looks at it: in the editor, the one of its first 3D view.
func _camera() -> Camera3D:
	if not is_inside_tree():
		return null
	if Engine.is_editor_hint():
		var view: SubViewport = Engine.get_singleton(&"EditorInterface").call(&"get_editor_viewport_3d", 0)
		return view.get_camera_3d() if view != null else null
	return get_viewport().get_camera_3d()


func _wake() -> void:
	if is_inside_tree():
		set_process(true)


func _show(key: StringName, value: Variant) -> void:
	if _look != null:
		_look.set_shader_parameter(key, value)


func _restyle() -> void:
	fluid.write_style(style)


func _show_image() -> void:
	if fluid.is_built() and shape == FlameFluid.Shape.IMAGE:
		fluid.write_image(image)


# --- its window -------------------------------------------------------------------------------


# The size or the shape changed: how much of the world its textures show, and where in them it burns.
func _reshape() -> void:
	_box = _box_now()
	var side := flame_height * 0.65 * room
	_window = _box.grow_individual(side, flame_height * 1.5 * room, side, flame_height * 0.3 * room)
	if not fluid.is_built():
		return
	var pixels := FlameFluid.pixels_of(_window.size, resolution)
	fluid.resize(pixels)
	var in_flames := Transform2D().scaled(Vector2.ONE / flame_height)
	fluid.write_shape(shape, in_flames * _window, in_flames * _box, thickness / flame_height, catches)
	_show(&"covers", covers if shape >= FlameFluid.Shape.IMAGE else 1.0)
	var is_body := shape == FlameFluid.Shape.BODIES
	_show(&"faces", Faces.FIXED if is_body else faces)
	var quad := _sheet.mesh as QuadMesh
	var middle := _window.get_center()
	quad.size = _window.size
	quad.center_offset = Vector3.ZERO if is_body else Vector3(middle.x, -middle.y, 0.0)
	_sheet.top_level = is_body
	if not is_body:
		_sheet.transform = Transform3D.IDENTITY
	_outline.resize(pixels)
	# The shader may turn it any way around the node.
	var far := maxf(
		_window.position.length(), maxf(_window.end.length(), absf(_window.position.y) + absf(_window.end.x))
	)
	var around := AABB(Vector3.ONE * -far, Vector3.ONE * far * 2.0)
	_sheet.custom_aabb = AABB() if is_body else around
	_seen.aabb = around
	_seen.top_level = is_body
	if not is_body:
		_seen.transform = Transform3D.IDENTITY


func _box_now() -> Rect2:
	var size := Vector2(width, thickness)
	match shape:
		FlameFluid.Shape.RING:
			size.y = width
		FlameFluid.Shape.IMAGE:
			var pixels := image.get_size() if image != null else Vector2.ONE
			size.y = width * pixels.y / maxf(pixels.x, 1.0)
		FlameFluid.Shape.BODIES:
			var room_of := _outline.box().size
			size = Vector2(Vector2(room_of.x, room_of.z).length(), room_of.y)
			# Seen from above, it is taller than it is high.
			size.y = maxf(size.y + size.x * 0.2, 0.01)
	return Rect2(size * -0.5, size)


# --- drawing ----------------------------------------------------------------------------------


func _build() -> void:
	if fluid.is_built():
		return
	_look = ShaderMaterial.new()
	_look.shader = LOOK
	_sheet = MeshInstance3D.new()
	_sheet.name = "Flames"
	_sheet.mesh = QuadMesh.new()
	_sheet.material_override = _look
	_sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_sheet.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	_sheet.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_sheet, false, INTERNAL_MODE_BACK)
	# Again: the game may have put more meshes in them since.
	_take_bodies()
	_box = _box_now()
	fluid.build(self, Vector2i(16, 16), _look)
	_seen = VisibleOnScreenNotifier3D.new()
	add_child(_seen, false, INTERNAL_MODE_BACK)
	if shape == FlameFluid.Shape.BODIES:
		_outline.build(self, Vector2i(16, 16))
		fluid.write(&"image", _outline.texture())
		fluid.write(&"image_is_alpha", true)
	_was_at = Vector3.INF
	_restyle()
	_show_image()
	fluid.write(&"lit", lit)
	fluid.write(&"unlit", unlit)
	_reshape()


func _unbuild() -> void:
	if not fluid.is_built():
		return
	fluid.unbuild()
	_sheet.queue_free()
	_sheet = null
	_seen.queue_free()
	_seen = null
	_look = null
	_outline.unbuild()


func _step(seconds: float, camera: Camera3D) -> void:
	var at := get_global_transform_interpolated().origin
	var plane := _plane(camera)
	if shape == FlameFluid.Shape.BODIES:
		at = _bodies_middle()
		plane = _outline.plane()
		_outline.draw()
	var gone := Vector3.ZERO if _was_at == Vector3.INF else (at - _was_at) * trails
	_was_at = at
	var in_plane := Vector2(gone.dot(plane.x.normalized()), -gone.dot(plane.y.normalized()))
	var scaled := Vector2(maxf(plane.x.length(), 0.0001), maxf(plane.y.length(), 0.0001))
	in_plane /= scaled
	var blows := Vector2(wind.dot(plane.x.normalized()), -wind.dot(plane.y.normalized())) / scaled
	fluid.write(&"gaps", Vector2(unlit_gaps, gaps))
	fluid.write(&"cut", floorf(_cuts))
	fluid.step(seconds, in_plane / _window.size, blows / flame_height)


# The way its sheet faces: x to its right, y up.
func _plane(camera: Camera3D) -> Basis:
	var own := global_basis
	if faces == Faces.FIXED or camera == null:
		return own
	var seen := camera.global_basis
	if faces == Faces.CAMERA:
		return Basis(seen.x * own.x.length(), seen.y * own.y.length(), seen.z)
	var to_eye := camera.global_position - global_position
	if camera.projection == Camera3D.PROJECTION_ORTHOGONAL:
		to_eye = seen.z
	var right := own.y.cross(to_eye)
	right = right.normalized() if right.length() > 0.0001 else seen.x
	return Basis(right * own.x.length(), own.y, to_eye)


# --- bodies -----------------------------------------------------------------------------------


# What burns, or its bodies, changed.
func _find_bodies() -> void:
	if not is_inside_tree():
		return
	_take_bodies()
	# With an eye or without it: it starts again.
	_unbuild()
	_wake()


func _take_bodies() -> void:
	var roots: Array[Node] = []
	if shape == FlameFluid.Shape.BODIES:
		roots.assign(bodies)
		if roots.is_empty():
			roots.append(get_parent())
	_outline.take(roots)


# The middle of the window: there is more room above the bodies than under them, for the flames.
func _bodies_middle() -> Vector3:
	return _outline.box().get_center() + Vector3.DOWN * _window.get_center().y
