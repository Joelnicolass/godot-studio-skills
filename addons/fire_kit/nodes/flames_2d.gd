@tool
@icon("res://addons/fire_kit/icons/flames_2d.svg")
class_name Flames2D
extends Node2D
## Fire in a 2D scene or on a HUD: a torch, a ring that fills up as a charge, a title in flames. It is a small fluid of
## its own: the flames rise, turn with the air and stay behind when it moves. Add it, choose a `style` and a `shape`,
## and move `lit`, `strength` or `burning` from the game. The editor shows it burning. Put out, it costs nothing.

## Nothing of it is left, after `burning` went off or `strength` to 0.
signal went_out

const LOOK := preload("res://addons/fire_kit/shaders/fire_canvas.gdshader")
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
## How far the fire has gone over its shape, from 0 to 1: a charge, a fuse, a title that catches. The way it goes is
## `catches`.
@export_range(0.0, 1.0, 0.001) var lit := 1.0:
	set(value):
		lit = clampf(value, 0.0, 1.0)
		fluid.write(&"lit", lit)
## About how tall the flames are, in pixels. The whole fire grows with it: its swirls, its speed, its window.
@export_range(1.0, 1000.0, 0.5, "or_greater", "suffix:px") var flame_height := 90.0:
	set(value):
		flame_height = maxf(value, 0.01)
		_reshape()

@export_group("Shape")
## What burns.
@export_enum("Line:0", "Ring:1", "Image:2") var shape: int = FlameFluid.Shape.LINE:
	set(value):
		shape = clampi(value, 0, FlameFluid.Shape.IMAGE)
		notify_property_list_changed()
		_show_image()
		_reshape()
		update_configuration_warnings()
## How wide what burns is, in pixels: the length of the line, across the ring, or the width of the drawing.
@export_range(1.0, 4000.0, 0.5, "or_greater", "suffix:px") var width := 70.0:
	set(value):
		width = maxf(value, 0.01)
		_reshape()
## How thick the line or the ring is, in pixels.
@export_range(0.5, 400.0, 0.5, "or_greater", "suffix:px") var thickness := 14.0:
	set(value):
		thickness = maxf(value, 0.01)
		_reshape()
## The drawing: it burns where it is opaque, or, if nothing in it is transparent, where it is light. Its green can say
## when each place catches (see `catches`).
@export var image: Texture2D:
	set(value):
		image = value
		_show_image()
		_reshape()
		update_configuration_warnings()
## Which way the fire goes over it as `lit` rises.
@export var catches := FlameFluid.Catches.BY_SHAPE:
	set(value):
		catches = value
		_reshape()
## How much the flames hide the drawing they come from: 0, and they only burn around it.
@export_range(0.0, 1.0, 0.01) var covers := 0.35:
	set(value):
		covers = value
		_show(&"covers", covers if shape == FlameFluid.Shape.IMAGE else 1.0)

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
## The wind, in pixels a second. The game sets it.
@export var wind := Vector2.ZERO

@export_group("Light")
## A light of the scene that this fire moves as it plays: its energy goes with the flames, and trembles.
@export var light: Light2D
## Its energy with the fire whole.
@export_range(0.0, 16.0, 0.01, "or_greater") var light_energy := 1.0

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
var _sheet: ColorRect
var _seen: VisibleOnScreenNotifier2D
# What it shows and the shape that burns, from the node.
var _window := Rect2()
var _box := Rect2()
var _was_at := Vector2.INF
var _cuts := 0.0


func _init() -> void:
	fluid.went_out.connect(_on_went_out)
	# So that it is told of the changes of the style it starts with.
	style = CAMPFIRE


func _ready() -> void:
	_wake()


func _exit_tree() -> void:
	_unbuild()


func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED:
		_wake()


func _process(delta: float) -> void:
	if light != null and not Engine.is_editor_hint():
		light.energy = light_energy * fluid.glow()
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
	# In the editor a notifier never says that it is on the screen.
	if seconds > 0.0 and (Engine.is_editor_hint() or _seen.is_on_screen()):
		_step(seconds)


## It burns `much` times more, all of it at once, and calms down in `seconds`: a charge that fills, a hit.
func flare(much := 1.0, seconds := 0.6) -> void:
	fluid.flare(much, seconds)


## Where the fire is getting now, in the scene, as `lit` rises along a line or a ring: for sparks, or a sound.
func tip() -> Vector2:
	var at := Vector2.ZERO
	match shape:
		FlameFluid.Shape.LINE:
			at.x = (lit - 0.5) * width
		FlameFluid.Shape.RING:
			at = Vector2.UP.rotated(lit * TAU) * width * 0.5
	return to_global(at)


func _validate_property(property: Dictionary) -> void:
	var is_image := shape == FlameFluid.Shape.IMAGE
	if (property["name"] in ["image", "covers"] and not is_image) or (property["name"] == "thickness" and is_image):
		property["usage"] = property["usage"] & ~PROPERTY_USAGE_EDITOR


func _get_configuration_warnings() -> PackedStringArray:
	var out := PackedStringArray()
	if style == null:
		out.append("No style: nothing is drawn. Drag one from addons/fire_kit/styles/ to style.")
	if shape == FlameFluid.Shape.IMAGE and image == null:
		out.append("No image: put in it the drawing that burns.")
	if catches == FlameFluid.Catches.FROM_IMAGE and shape != FlameFluid.Shape.IMAGE:
		out.append("Only a drawing says when each place catches: choose another way in catches.")
	return out


func _on_went_out() -> void:
	went_out.emit()


func _can_draw() -> bool:
	if style == null or not is_visible_in_tree() or DisplayServer.get_name() == "headless":
		return false
	return not Engine.is_editor_hint() or preview_in_editor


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


# The size or the shape changed: how much of the scene its textures show, and where in them it burns.
func _reshape() -> void:
	var size := Vector2(width, thickness)
	if shape == FlameFluid.Shape.RING:
		size.y = width
	elif shape == FlameFluid.Shape.IMAGE:
		var pixels := image.get_size() if image != null else Vector2.ONE
		size.y = width * pixels.y / maxf(pixels.x, 1.0)
	_box = Rect2(size * -0.5, size)
	var side := flame_height * 0.65 * room
	_window = _box.grow_individual(side, flame_height * 1.5 * room, side, flame_height * 0.3 * room)
	if not fluid.is_built():
		return
	fluid.resize(FlameFluid.pixels_of(_window.size, resolution))
	var in_flames := Transform2D().scaled(Vector2.ONE / flame_height)
	fluid.write_shape(
		shape as FlameFluid.Shape, in_flames * _window, in_flames * _box, thickness / flame_height, catches
	)
	_show(&"covers", covers if shape == FlameFluid.Shape.IMAGE else 1.0)
	_sheet.position = _window.position
	_sheet.size = _window.size
	_seen.rect = _window


func _build() -> void:
	if fluid.is_built():
		return
	_look = ShaderMaterial.new()
	_look.shader = LOOK
	_sheet = ColorRect.new()
	_sheet.name = "Flames"
	_sheet.material = _look
	_sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_sheet, false, INTERNAL_MODE_BACK)
	_seen = VisibleOnScreenNotifier2D.new()
	add_child(_seen, false, INTERNAL_MODE_BACK)
	fluid.build(self, Vector2i(16, 16), _look)
	_was_at = Vector2.INF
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
	_seen.queue_free()
	_sheet = null
	_seen = null
	_look = null


func _step(seconds: float) -> void:
	var at := global_position
	var to_own := global_transform.affine_inverse()
	var gone := Vector2.ZERO if _was_at == Vector2.INF else to_own.basis_xform(at - _was_at) * trails
	_was_at = at
	fluid.write(&"gaps", Vector2(unlit_gaps, gaps))
	fluid.write(&"cut", floorf(_cuts))
	fluid.step(seconds, gone / _window.size, to_own.basis_xform(wind) / flame_height)
