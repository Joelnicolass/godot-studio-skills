@tool
@icon("res://addons/filter_kit/icons/screen_filter.svg")
class_name ScreenFilter
extends Node
## Draws the finished picture again in a style (a palette, big pixels, a tube TV, film, a grade): one full-screen
## pass on a canvas layer of its own, over every 3D thing and every canvas layer under `layer`, and under the rest
## (the HUD). Put it anywhere in the scene and give it a `style` (`addons/filter_kit/styles/`). It shows in the
## editor's 2D and 3D views too. Nothing is added to the scene: the layer and its rectangle are the node's own.
## Two filters chain: the higher layer (on the same layer, the later in the tree) draws over the other's result.

## The shader every filter draws with.
const SHADER := preload("res://addons/filter_kit/shaders/screen_filter.gdshader")
## How fast the shutter follows a change in the camera's turn (per second), and the turn in one frame that is a cut.
const TURN_EASE := 45.0
const CUT_ANGLE := PI / 4.0

# FilterStyle's values and their types, read once (for the overrides).
static var _names := {}

## What it looks like. Empty: nothing is drawn.
@export var style: FilterStyle:
	set(value):
		if style != null and style.changed.is_connected(_refresh):
			style.changed.disconnect(_refresh)
		style = value
		if style != null:
			style.changed.connect(_refresh)
		_refresh()
## Off: nothing is drawn, and `amount` is kept (a pause menu, a photo mode).
@export var enabled := true:
	set(value):
		enabled = value
		_show()
## How much of the style is drawn: it multiplies the style's own `amount` (a fade in or out, a menu's slider).
## Changing it only changes that number in the shader, so it can be tweened.
@export_range(0.0, 1.0, 0.01) var amount := 1.0:
	set(value):
		amount = clampf(value, 0.0, 1.0)
		_show()
## The canvas layer it draws on: it covers the 3D picture and every canvas layer under this one, and nothing on it
## or above. -1 leaves layer 0 (the default canvas, where 2D nodes and Controls are when no CanvasLayer holds them)
## and every HUD alone: right for a 3D game. In a 2D game the world is on layer 0: use 1, with the HUD on 2 or more.
@export var layer := -1:
	set(value):
		layer = value
		if _layer != null:
			_layer.layer = value
		update_configuration_warnings()
@export_group("Spot", "spot_")
## A round spot the picture is clear in; outside it gets what the style's **Spot** group says (a lens that closes
## around something, a torch, a peephole). How much of it: 0 none. These only change numbers in the shader, so a
## game can set them in every frame: after the camera has moved, or the spot goes a frame behind.
@export_range(0.0, 1.0, 0.01) var spot_strength := 0.0:
	set(value):
		var was_on := spot_strength > 0.0
		spot_strength = clampf(value, 0.0, 1.0)
		_place_spot()
		if was_on != (spot_strength > 0.0):
			# A style that is only a spot draws nothing while it is off.
			_show()
			update_configuration_warnings()
## Where its middle is on the screen: 0.5, 0.5 is the middle. For a thing in 3D, `camera.unproject_position()` divided
## by the viewport's size (`lens_curve` carries the spot with the picture).
@export var spot_center := Vector2(0.5, 0.5):
	set(value):
		spot_center = value
		_place_spot()
## Its radius, a share of the screen's height. 0: it is closed, and nothing is clear.
@export_range(0.0, 1.0, 0.01, "or_greater") var spot_radius := 0.3:
	set(value):
		spot_radius = maxf(value, 0.0)
		_place_spot()
## How hard the air boils outside it, times the style's `spot_warp`: over 1 it pushes and smears the picture that many
## times farther, and boils that much faster too.
@export_range(0.0, 1.0, 0.01, "or_greater") var spot_stir := 1.0:
	set(value):
		spot_stir = maxf(value, 0.0)
		_place_spot()
## How far out from the rim the air boils, in radii of the spot. It goes in tongues: some fall short, and some get
## nearly twice as far. 0: it does not boil.
@export_range(0.0, 6.0, 0.01, "or_greater") var spot_reach := 1.0:
	set(value):
		spot_reach = maxf(value, 0.0)
		_place_spot()
@export_group("Adrift")
## How much the whole picture warps, with nothing in the scene that does it (a dream, a blow to the head, a world that
## changes), in swells that come and go: 1 is as the style's **Warp** group says (`warp_bend`, `warp_smear`,
## `warp_fringe`), and over 1 it goes that many times farther. 0: none. As `echoes`, it only changes a number in the
## shader: it can be tweened.
@export_range(0.0, 1.0, 0.01, "or_greater") var adrift := 0.0:
	set(value):
		var was_on := adrift > 0.0
		adrift = maxf(value, 0.0)
		_place_spot()
		if was_on != (adrift > 0.0):
			update_configuration_warnings()
## How much of the picture is seen again over itself, a little bigger and with its colours apart, in patches that come
## and go: two exposures on one film. It takes nothing from the style, and shows with any. 0: none.
@export_range(0.0, 1.0, 0.01) var echoes := 0.0:
	set(value):
		var was_on := echoes > 0.0
		echoes = clampf(value, 0.0, 1.0)
		_place_spot()
		if was_on != (echoes > 0.0):
			# A style that changes nothing is drawn while there are echoes.
			_show()
@export_group("")
## Values that win over every style's own, by name (`pixel_size` 0 keeps a pixel-art game's own pixels in every
## style). The style's file is not changed. From code, `set_override()` and `clear_override()`, or assign a whole new
## dictionary (a value changed inside this one is not seen).
@export var overrides := {}:
	set(value):
		overrides = _clean(value)
		_refresh()
## Shows the style in the editor's 2D and 3D views.
@export var preview_in_editor := true:
	set(value):
		preview_in_editor = value
		_refresh()

var _material := ShaderMaterial.new()
var _layer: CanvasLayer
var _rect: ColorRect
var _drawn: FilterStyle
var _shown := false
var _grain_frame := -1.0
# The shutter follows the turn of the viewport's 3D camera: the camera and how it stood a frame ago, and the turn.
var _camera: Camera3D
var _camera_basis := Basis.IDENTITY
var _turn := Vector3.ZERO
# How many whorls have flowed out of every ScreenWarp3D and of the spot, and through a picture adrift: added up, so a
# new `warp_speed` does not make them jump.
var _warp_time := 0.0
# The editor's 3D views each get a rectangle of their own over the picture, and its own material (a view's screen
# may be linear when the game's is not).
var _overlays: Array[ColorRect] = []


func _init() -> void:
	_material.shader = SHADER


func _enter_tree() -> void:
	if _layer == null:
		_layer = CanvasLayer.new()
		_layer.name = "Layer"
		_layer.layer = layer
		_rect = ColorRect.new()
		_rect.name = "Picture"
		_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
		_rect.material = _material
		_layer.add_child(_rect)
		add_child(_layer, false, INTERNAL_MODE_FRONT)
	_refresh()


func _ready() -> void:
	set_process(_shown)


func _exit_tree() -> void:
	_forget_turn()
	_drop_overlays()


func _notification(what: int) -> void:
	# A paused game would keep the smear of the last turn for the whole pause.
	if what == NOTIFICATION_PAUSED:
		_forget_turn()


# Only while it draws: HDR 2D can be turned on or off while the game runs, the grain counts its frames, and the
# shutter follows the camera.
func _process(delta: float) -> void:
	_follow_screen(_material, _rect)
	for overlay in _overlays:
		if is_instance_valid(overlay):
			_follow_screen(overlay.material as ShaderMaterial, overlay)
	# In the editor the grain stands still: a moving one would keep the editor drawing.
	if _drawn != null and _drawn.grain_strength > 0.0 and not Engine.is_editor_hint():
		var frame := floorf(Time.get_ticks_msec() * 0.001 * _drawn.grain_fps)
		if frame != _grain_frame:
			_grain_frame = frame
			_material.set_shader_parameter(&"grain_frame", fmod(frame, 4096.0))
			for overlay in _overlays:
				if is_instance_valid(overlay):
					(overlay.material as ShaderMaterial).set_shader_parameter(&"grain_frame", fmod(frame, 4096.0))
	if _drawn != null and not Engine.is_editor_hint():
		_follow_turn(delta)
	if _drawn != null and (_drawn.warps() or echoes > 0.0):
		if not Engine.is_editor_hint():
			_warp_time = fmod(_warp_time + _air_seconds(delta) * _drawn.warp_speed, 4096.0)
		_follow_warps.call_deferred()


## What it draws: `style` with `overrides` over it. With no overrides it is `style` itself, shared with every filter
## using it: change it there and they all change. Null with no style.
func drawn_style() -> FilterStyle:
	if _drawn == null:
		_drawn = _apply_overrides()
	return _drawn


## Sets one value over every style, by name (`pixel_size` 0: the picture's own pixels). The style's file is not
## changed. A name that is not a style value, or a value of the wrong type, is warned and left out.
func set_override(value_name: StringName, value: Variant) -> void:
	var problem := _override_problem(value_name, value)
	if not problem.is_empty():
		push_warning("ScreenFilter: %s" % problem)
	var copy := overrides.duplicate()
	copy[value_name] = value
	overrides = copy


## Gives the style its own value back.
func clear_override(value_name: StringName) -> void:
	if overrides.has(value_name):
		var copy := overrides.duplicate()
		copy.erase(value_name)
		overrides = copy


## The filter's material, to read what it draws. What you write to it is lost at the next change of the style or the
## overrides, and never reaches the editor's 3D views: change the style or `overrides` instead.
func material() -> ShaderMaterial:
	return _material


## Whether `viewport` keeps its 2D in linear light: HDR 2D on, in Forward+ or Mobile (Compatibility keeps the screen's
## values with HDR 2D too). The filter encodes the screen it reads then, and decodes what it writes.
static func linear_screen(viewport: Viewport) -> bool:
	return (
		viewport != null
		and viewport.use_hdr_2d
		and RenderingServer.get_current_rendering_method() != "gl_compatibility"
	)


## How a camera that turned from `before` to `after` in `delta` seconds moves the picture: x and y in screens per
## second at the middle (right and down), z in radians per second around it (clockwise). INF for a cut.
static func picture_turn(before: Basis, after: Basis, delta: float, projection: Projection) -> Vector3:
	var turned := (before.inverse() * after).get_rotation_quaternion()
	if turned.w < 0.0:
		turned = -turned
	# Not get_axis(): under half a degree (a slow turn, or many frames a second) what it returns is not one long.
	var axis := Vector3(turned.x, turned.y, turned.z)
	var half_sine := axis.length()
	if half_sine < 0.000001 or delta <= 0.0:
		return Vector3.ZERO
	var angle := 2.0 * atan2(half_sine, turned.w)
	if angle > CUT_ANGLE:
		return Vector3.INF
	var speed := axis / half_sine * angle / delta
	return Vector3(speed.y * projection.x.x * 0.5, speed.x * projection.y.y * 0.5, speed.z)


func _get_configuration_warnings() -> PackedStringArray:
	var out := PackedStringArray()
	if style == null:
		out.append("No style: nothing is drawn. Drag one from addons/filter_kit/styles/ to style.")
	for key: StringName in overrides:
		var problem := _override_problem(key, overrides[key])
		if not problem.is_empty():
			out.append("overrides: %s" % problem)
	var drawn := drawn_style()
	if (
		drawn != null
		and drawn.palette_mode == FilterStyle.PaletteMode.ZONES
		and not drawn.palette_colors.is_empty()
		and drawn.palette_colors.size() < drawn.palette_row_size
	):
		out.append("The style's ZONES palette has fewer colours than one row (palette_row_size): it draws no palette.")
	if drawn != null and drawn.lut_picture != null and drawn.lut_size() == 0:
		out.append("The style's lut_picture is not a strip as wide as its height squared (1024 x 32): it draws no LUT.")
	if drawn != null and spot_strength > 0.0 and not drawn.spots():
		out.append("The spot is on and the style changes nothing outside it: raise spot_dim or spot_blur (group Spot).")
	if drawn != null and adrift > 0.0 and not drawn.warps():
		out.append("adrift is on and the style does not warp: raise warp_bend or warp_smear (group Warp).")
	if Engine.is_editor_hint() and is_inside_tree() and layer <= 0:
		var root := get_tree().edited_scene_root
		if root != null and _has_world_2d(root):
			out.append(
				"The scene has 2D nodes on layer 0, drawn over this filter: set layer to 1 (the HUD on 2 or more)."
			)
	return out


# The style changed (or the overrides, or the preview): every value again.
func _refresh() -> void:
	_drawn = _apply_overrides()
	if _drawn != null:
		_write(_material, _rect)
	_show(true)
	update_configuration_warnings()
	if Engine.is_editor_hint():
		ScreenWarp3D.refresh_warnings()


# Shown or hidden, and the amount: all that `amount`, `enabled` and turning the spot or the echoes on or off change.
func _show(rewrite := false) -> void:
	var showing := _drawn != null and enabled and amount * _drawn.amount > 0.0
	showing = showing and (echoes > 0.0 or _drawn.draws(spot_strength > 0.0))
	if Engine.is_editor_hint() and not preview_in_editor:
		showing = false
	var mixed := _drawn.amount * amount if _drawn != null else 0.0
	_material.set_shader_parameter(&"amount", mixed)
	if _rect != null:
		_rect.visible = showing
	var fresh := showing and (rewrite or not _shown)
	_shown = showing
	if not showing:
		_forget_turn()
	if is_inside_tree():
		set_process(showing)
	_sync_overlays(showing, rewrite, mixed)
	# Before its first frame is drawn: what is left in the shader is from when it was last seen.
	if fresh:
		_follow_warps.call_deferred()


func _write(target: ShaderMaterial, rect: CanvasItem) -> void:
	var values := _drawn.uniforms()
	values[&"amount"] = _drawn.amount * amount
	for key: StringName in values:
		target.set_shader_parameter(key, values[key])
	_write_spot(target)
	_follow_screen(target, rect)


func _place_spot() -> void:
	_write_spot(_material)
	for overlay in _overlays:
		if is_instance_valid(overlay):
			_write_spot(overlay.material as ShaderMaterial)


# What the game moves in every frame. The spot, in the shader's order: its middle, its radius and how much of it.
func _write_spot(target: ShaderMaterial) -> void:
	target.set_shader_parameter(&"spot", Vector4(spot_center.x, spot_center.y, spot_radius, spot_strength))
	target.set_shader_parameter(&"spot_stir", spot_stir)
	target.set_shader_parameter(&"spot_reach", spot_reach)
	# With a style that does not warp it would cost its taps and move nothing.
	target.set_shader_parameter(&"adrift", adrift if _drawn != null and _drawn.warps() else 0.0)
	target.set_shader_parameter(&"echoes", echoes)


func _follow_screen(target: ShaderMaterial, rect: CanvasItem) -> void:
	var viewport := rect.get_viewport() if rect != null and rect.is_inside_tree() else null
	var linear := linear_screen(viewport)
	if linear != target.get_shader_parameter(&"linear_screen"):
		target.set_shader_parameter(&"linear_screen", linear)


# How the camera's turn moves the picture now. Eased over a few frames, so a mouse's uneven steps do not flicker; a
# new camera, or a jump no hand makes (a cut), starts from still.
func _follow_turn(delta: float) -> void:
	var viewport := _rect.get_viewport()
	if viewport == null or (_drawn.shutter_open <= 0.0 and _drawn.shutter_roll <= 0.0):
		_forget_turn()
		return
	var camera := viewport.get_camera_3d()
	var turn := Vector3.ZERO
	if camera != null:
		# As it is drawn: between two physics ticks, with physics interpolation.
		var basis := camera.get_global_transform_interpolated().basis.orthonormalized()
		# The shutter is open for real seconds: a hand turns as fast in slow motion.
		var seconds := delta / Engine.time_scale if Engine.time_scale > 0.0 else 0.0
		if camera == _camera and seconds > 0.0 and camera.projection != Camera3D.PROJECTION_ORTHOGONAL:
			var now := picture_turn(_camera_basis, basis, seconds, camera.get_camera_projection())
			turn = _turn.lerp(now, 1.0 - exp(-seconds * TURN_EASE)) if now != Vector3.INF else Vector3.ZERO
			if turn.length_squared() < 0.0001:
				turn = Vector3.ZERO
		_camera_basis = basis
	_camera = camera
	_set_turn(turn)


# How many seconds go by for the air that boils. Around the things of the world, the game's: slow motion slows it with
# them. While the whole picture is adrift or the spot boils, real ones, as the shutter's (it is in front of the lens),
# and faster when the spot is stirred.
func _air_seconds(delta: float) -> float:
	if Engine.time_scale <= 0.0:
		return delta
	var real := delta / Engine.time_scale
	var seconds := lerpf(delta, real, minf(maxf(adrift, echoes), 1.0))
	if _drawn.spot_warp * spot_reach > 0.0:
		seconds = lerpf(seconds, real * maxf(spot_stir, 1.0), spot_strength)
	return seconds


# Where every ScreenWarp3D is on the screen now. Always deferred: every node has moved by then, so the picture warps
# where the thing is drawn and not where it was a frame ago (and the filter may have been hidden or taken out since).
func _follow_warps() -> void:
	if not _shown or _drawn == null or not is_inside_tree():
		return
	if not Engine.is_editor_hint():
		_material.set_shader_parameter(&"warp_time", _warp_time)
		_write_warps(_material, _rect.get_viewport())
	# In the editor's 3D views the whorls stand still, as the grain does.
	for overlay in _overlays:
		if is_instance_valid(overlay):
			_write_warps(overlay.material as ShaderMaterial, overlay.get_viewport())


func _write_warps(target: ShaderMaterial, viewport: Viewport) -> void:
	var camera := viewport.get_camera_3d() if viewport != null else null
	var seen := PackedVector4Array()
	var frays := PackedVector2Array()
	if camera != null and _drawn.warps():
		seen = ScreenWarp3D.seen_by(camera, _drawn.warp_reach, frays)
	var count := seen.size()
	# Only what changed: writing the same again would keep the editor drawing.
	if count != target.get_shader_parameter(&"warp_count"):
		target.set_shader_parameter(&"warp_count", count)
	seen.resize(ScreenWarp3D.MOST)
	if count > 0 and seen != target.get_shader_parameter(&"warps"):
		target.set_shader_parameter(&"warps", seen)
	frays.resize(ScreenWarp3D.MOST)
	if count > 0 and frays != target.get_shader_parameter(&"warp_frays"):
		target.set_shader_parameter(&"warp_frays", frays)


# How the camera stood is old by the time the filter follows it again.
func _forget_turn() -> void:
	_camera = null
	_set_turn(Vector3.ZERO)


func _set_turn(turn: Vector3) -> void:
	if turn != _turn:
		_turn = turn
		_material.set_shader_parameter(&"turn", turn)


func _apply_overrides() -> FilterStyle:
	if style == null or overrides.is_empty():
		return style
	var copy := style.duplicate() as FilterStyle
	for key: StringName in overrides:
		if _override_problem(key, overrides[key]).is_empty():
			copy.set(key, overrides[key])
	return copy


# Why an override is left out ("" when it is not): a name that is not a style value, or a value of another type.
static func _override_problem(key: StringName, value: Variant) -> String:
	var names := _style_names()
	if not names.has(key):
		return "%s is not a FilterStyle value." % key
	var wanted: int = names[key]
	var given := typeof(value)
	var numbers := [TYPE_INT, TYPE_FLOAT]
	if given == wanted or (numbers.has(wanted) and numbers.has(given)):
		return ""
	return "%s takes a %s, not a %s." % [key, type_string(wanted), type_string(given)]


# FilterStyle's values (what `overrides` may hold), and their types.
static func _style_names() -> Dictionary:
	if _names.is_empty():
		for info in FilterStyle.new().get_property_list():
			if info["usage"] & PROPERTY_USAGE_SCRIPT_VARIABLE and info["usage"] & PROPERTY_USAGE_STORAGE:
				_names[StringName(info["name"])] = info["type"]
	return _names


# The keys as StringName, whatever the game wrote ("pixel_size" or &"pixel_size").
static func _clean(value: Dictionary) -> Dictionary:
	var out := {}
	for key: Variant in value:
		out[StringName(str(key))] = value[key]
	return out


# Whether 2D nodes are drawn on layer 0 (not inside a CanvasLayer, another viewport or a 3D branch): over a filter at
# 0 or less.
static func _has_world_2d(node: Node) -> bool:
	if node is CanvasLayer or node is SubViewport or node is Node3D:
		return false
	if node is Node2D:
		return true
	for child in node.get_children():
		if _has_world_2d(child):
			return true
	return false


# The editor's 3D views: a rectangle over each, as the game would draw over its 3D picture. Only for a filter of the
# edited scene's own view (one inside a SubViewport covers that viewport, not the 3D views).
func _sync_overlays(showing: bool, rewrite: bool, mixed: float) -> void:
	if not Engine.is_editor_hint() or not is_inside_tree():
		return
	if not showing or not _previews_3d():
		_drop_overlays()
		return
	# Looked up by name: EditorInterface is not in an exported game.
	var editor := Engine.get_singleton(&"EditorInterface")
	if editor == null:
		return
	if _overlays.is_empty():
		rewrite = true
		for index in 4:
			var view: SubViewport = editor.call(&"get_editor_viewport_3d", index)
			if view == null:
				continue
			var overlay := ColorRect.new()
			overlay.name = "ScreenFilterPreview"
			overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
			overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
			overlay.material = ShaderMaterial.new()
			(overlay.material as ShaderMaterial).shader = SHADER
			# A readable name: a second filter's overlay is ScreenFilterPreview2, not @ColorRect@….
			view.add_child(overlay, true, INTERNAL_MODE_BACK)
			_overlays.append(overlay)
	for overlay in _overlays:
		if not is_instance_valid(overlay):
			continue
		if rewrite:
			_write(overlay.material as ShaderMaterial, overlay)
		else:
			(overlay.material as ShaderMaterial).set_shader_parameter(&"amount", mixed)


func _previews_3d() -> bool:
	var root := get_tree().edited_scene_root
	return root != null and (root == self or root.is_ancestor_of(self)) and get_viewport() == root.get_viewport()


func _drop_overlays() -> void:
	for overlay in _overlays:
		if is_instance_valid(overlay):
			overlay.get_parent().remove_child(overlay)
			overlay.queue_free()
	_overlays.clear()
