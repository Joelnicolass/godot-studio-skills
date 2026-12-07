@tool
@icon("res://addons/sky_kit/icons/sky_cloud_buffer.svg")
class_name SkyCloudBuffer
extends Node
## The volumetric clouds of the whole view marched once, a little each frame, for the sky and a
## SkyCloudPass to read: the same clouds for a sixteenth of the rays at half resolution, so the
## grain the steps leave is averaged away and the decks can take more steps. Without it the sky
## marches its SkyVolumetric decks every frame (as half-resolution pixels) and the pass every pixel
## that shows the world through them.
##
## A buffer half the screen's size each way (resolution), drawn in three 2D viewports, its own
## children: one marches a pixel in four of it each frame (each 2 x 2 block in 4 frames, each frame's
## steps starting elsewhere), one lays them over what it held the frames before, moved to where the
## camera looks now and kept within the spread of the new pixels around it (their mean give or take
## their deviation), one keeps that for the next frame (shaders/sky_cloud_buffer.gdshaderinc). The
## sky lays it instead of marching its decks; a SkyCloudPass reads it where the world is past every
## deck and marches the rest (a peak inside a deck, a plane inside the clouds).
##
## It follows one camera: a second camera (split screen, a camera far away) marches its own clouds,
## as without it. A fast turn shows the clouds that come in softer for a few frames, and flying
## through them smears their edges a little. Presentation only: with no display (a dedicated
## server) it makes nothing.

## How many pixels the buffer has, a share of the screen's each way.
enum Resolution {
	FULL,  ## As many as the screen: sharpest, costs the most (a quarter of the screen's rays each frame).
	HALF,  ## Half each way: the usual (a sixteenth of the rays each frame).
	QUARTER,  ## A quarter each way: cheapest, soft.
}

## Which pixel of each 2 x 2 block is marched, frame after frame.
const PATTERN := [Vector2i(0, 0), Vector2i(1, 1), Vector2i(1, 0), Vector2i(0, 1)]
## The group every SkyCloudBuffer in the tree is in (a SkyCloudPass finds it through it).
const GROUP := &"sky_kit_cloud_buffers"
## A camera that moves farther than this in a frame starts the buffer again (a cut, a teleport), in
## metres.
const JUMP_M := 200.0
## How much of a pixel's new light goes into the buffer (the rest is what it held).
const BLEND := 0.35
## Frames after a start that show only the march (it has nothing to keep yet).
const WARM_UP := 4
const MARCH_INCLUDE := "res://addons/sky_kit/shaders/sky_cloud_buffer_march.gdshaderinc"
const RESOLVE_SHADER := preload("res://addons/sky_kit/shaders/sky_cloud_buffer_resolve.gdshader")
const COPY_SHADER := preload("res://addons/sky_kit/shaders/sky_cloud_buffer_copy.gdshader")
const NO_CLOUDS := "res://addons/sky_kit/textures/no_clouds.png"

## The clouds it holds. Empty: every SkyVolumetric deck of a SkyComposer's recipe in the scene (the
## clouds the sky draws).
@export var clouds: SkyVolumetric:
	set(value):
		clouds = value
		if is_inside_tree():
			_use(_wanted())
## The camera it follows. Empty: the viewport's current camera.
@export var camera: Camera3D
## How many pixels the buffer has: half the screen's each way is the usual.
@export var resolution := Resolution.HALF:
	set(value):
		resolution = value
		reset()
## Uses it in the editor's 3D view.
@export var preview_in_editor := true

var _march: SubViewport
var _resolve: SubViewport
var _history: SubViewport
var _march_material: ShaderMaterial
var _resolve_material: ShaderMaterial
var _march_shader: Shader
# The decks held (SkyVolumetric). Untyped: in Godot 4.7.2 a typed array of a script class here keeps
# objects alive at exit once other scripts are loaded in a certain order.
var _drawn: Array = []
var _holds: Array = []
var _on := false
var _frame := 0
var _since_start := 0
var _previous := Projection.IDENTITY
var _last_at := Vector3.INF
var _last_projection := Projection.IDENTITY
var _looked := -1000
var _written := {}
var _renderer := RenderingServer.get_current_rendering_method()


func _enter_tree() -> void:
	# With no display it follows its clouds (their shader, their warnings) but draws nothing.
	add_to_group(GROUP)
	var display := not _headless()
	if display:
		SkyGlobals.declare()
	# What it wrote before it left may have been written over since.
	_written.clear()
	_make_materials()
	if display:
		_make_viewports()
	_looked = -1000
	_use(_wanted())
	reset()
	if display and not RenderingServer.frame_pre_draw.is_connected(_before_draw):
		RenderingServer.frame_pre_draw.connect(_before_draw)


func _exit_tree() -> void:
	if RenderingServer.frame_pre_draw.is_connected(_before_draw):
		RenderingServer.frame_pre_draw.disconnect(_before_draw)
	_turn(false)
	for volume: SkyVolumetric in _drawn:
		if volume.changed.is_connected(_on_clouds_changed):
			volume.changed.disconnect(_on_clouds_changed)
	_drawn = []
	_holds = []


func _process(_delta: float) -> void:
	if _march_material == null:
		return
	if clouds == null:
		# The composer's recipe may change: look again now and then.
		var frame := Engine.get_process_frames()
		if frame - _looked >= 30:
			_looked = frame
			_use(_find_clouds())


## Starts again from what it marches next (after a cut the camera makes that it does not see: it
## sees a jump over [constant JUMP_M], a new size and a new field of view by itself).
func reset() -> void:
	_since_start = 0
	_last_at = Vector3.INF


## Whether it holds clouds now: with decks that draw in this renderer, a perspective camera to follow,
## and a display.
func is_drawing() -> bool:
	return _on


## The decks it holds (SkyVolumetric): [member clouds], or the ones it found in a SkyComposer's
## recipe.
func drawn_clouds() -> Array:
	return _drawn


## The buffer (what the sky and a SkyCloudPass read through skykit_cloud_buffer), or null with no
## display. Its light is premultiplied; in Compatibility kept as skykit_cloud_buffer_encode() does.
func texture() -> Texture2D:
	return _resolve.get_texture() if _resolve != null else null


## The march's shader for [param volumes] (the decks, in any order): their uniforms (the prefixes of
## [method SkyCloudPass.prefix_of]) and, for each pixel, every deck along its ray in the order the
## ray meets them. [param volumes] holds SkyVolumetric (an untyped Array: in Godot 4.7.2 a static
## function whose parameter is a typed array of a script class keeps objects alive at exit).
static func shader_code(volumes: Array) -> String:
	var lines := PackedStringArray()
	lines.append(
		"// Written by a SkyCloudBuffer from its SkyVolumetric decks: one pixel in four of its buffer, marched."
	)
	lines.append("shader_type canvas_item;")
	lines.append("render_mode blend_disabled;")
	lines.append("")
	lines.append('#include "%s"' % MARCH_INCLUDE)
	lines.append("")
	var code := PackedStringArray()
	for i in volumes.size():
		var volume := volumes[i] as SkyVolumetric
		var p := SkyCloudPass.prefix_of(i)
		for property in volume._sky_uniforms():
			# Colours come in linear light, set by the buffer as numbers: a 2D shader decodes a colour
			# in Forward+ and Mobile and not in Compatibility.
			lines.append(volume.uniform_line(property, p).replace(" : source_color", ""))
		lines.append("")
		code.append(volume.volume_code(p, false))
	lines.append("void fragment() {")
	lines.append("\tvec3 dir;")
	lines.append("\tfloat jitter;")
	lines.append("\tfloat pixel_angle;")
	lines.append("\tskykit_cloud_buffer_ray(UV, dir, jitter, pixel_angle);")
	lines.append("\tvec4 clouds = vec4(0.0);")
	if not volumes.is_empty():
		var call := (
			"clouds = skykit_volume_under(clouds, skykit_volume_clouds(skykit_buffer_camera, dir, 1e9, jitter, "
			+ "pixel_angle, %snoise, %s));"
		)
		# Front to back: looking up the lowest deck is in front, looking down the highest.
		var order := SkyRecipe.top_down(volumes)
		order.reverse()
		var indent := "\t"
		if volumes.size() > 1:
			lines.append("\tif (dir.y >= 0.0) {")
			indent = "\t\t"
		_append_front_to_back(lines, indent, order, call, code)
		if volumes.size() > 1:
			lines.append("\t} else {")
			order.reverse()
			_append_front_to_back(lines, indent, order, call, code)
			lines.append("\t}")
	lines.append("\tCOLOR = skykit_cloud_buffer_encode(clouds);")
	lines.append("}")
	return "\n".join(lines) + "\n"


# The decks' calls in `order`, front first; each after the first only while the pixel is not covered.
static func _append_front_to_back(
	lines: PackedStringArray, indent: String, order: Array[int], call: String, code: PackedStringArray
) -> void:
	for k in order.size():
		var i := order[k]
		var line := call % [SkyCloudPass.prefix_of(i), code[i]]
		lines.append(indent + (line if k == 0 else "if (clouds.a < 0.995) {\n%s\t%s\n%s}" % [indent, line, indent]))


func _get_configuration_warnings() -> PackedStringArray:
	var out := PackedStringArray()
	var drawn := _drawn if not _drawn.is_empty() else _wanted()
	if drawn.is_empty():
		out.append("No volumetric clouds to hold: set 'clouds', or give a SkyComposer's recipe a SkyVolumetric.")
		return out
	if _active(drawn).is_empty():
		var on := 0
		for volume: SkyVolumetric in drawn:
			on += 1 if volume.enabled else 0
		if on == 0:
			out.append("The clouds are turned off (their 'enabled'): it holds nothing.")
		elif _renderer == "gl_compatibility":
			var why := "In Compatibility these clouds give way to 2D clouds (their on_compatibility is FALLBACK),"
			out.append(why + " so it holds nothing. DRAW marches them here too.")
	var view := _view_camera()
	if view != null and view.projection != Camera3D.PROJECTION_PERSPECTIVE:
		out.append("Its camera is not a perspective one: it holds nothing, and the clouds are marched as without it.")
	var root := _scene_root()
	if root != null:
		for node in root.find_children("*", "SkyCloudBuffer", true, false):
			if node != self:
				out.append(
					"Another SkyCloudBuffer (%s) is in the scene: keep one (they share the sky's buffer)." % node.name
				)
				break
		for node in root.find_children("*", "SkyCloudPass", true, false):
			var theirs := (node as SkyCloudPass).drawn_clouds()
			if not theirs.is_empty() and theirs != drawn:
				var what := "The SkyCloudPass %s draws other clouds than these: it marches them itself." % node.name
				out.append(what)
	return out


func _make_materials() -> void:
	if _march_material != null:
		return
	_march_shader = Shader.new()
	# Code before the material takes it: a 2D material given a shader with no code yet draws
	# nothing it is given later (Godot 4.7.2).
	_march_shader.code = shader_code([])
	_march_material = ShaderMaterial.new()
	_march_material.shader = _march_shader
	_resolve_material = ShaderMaterial.new()
	_resolve_material.shader = RESOLVE_SHADER


func _make_viewports() -> void:
	if _march != null:
		return
	var copy := ShaderMaterial.new()
	copy.shader = COPY_SHADER
	_resolve = _viewport(self, _resolve_material)
	_resolve.name = "Buffer"
	# Inside the buffer's viewport, so it is drawn first each frame.
	_march = _viewport(_resolve, _march_material)
	_march.name = "March"
	_history = _viewport(self, copy)
	_history.name = "History"
	_resolve_material.set_shader_parameter(&"march", _march.get_texture())
	_resolve_material.set_shader_parameter(&"history", _history.get_texture())
	copy.set_shader_parameter(&"source", _resolve.get_texture())


func _viewport(parent: Node, material: ShaderMaterial) -> SubViewport:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(2, 2)
	viewport.disable_3d = true
	viewport.transparent_bg = true
	viewport.use_hdr_2d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	var rect := ColorRect.new()
	rect.material = material
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	viewport.add_child(rect)
	parent.add_child(viewport, false, Node.INTERNAL_MODE_BACK)
	return viewport


func _use(volumes: Array) -> void:
	if volumes == _drawn and _march_shader != null and not _march_shader.code.is_empty():
		return
	for volume: SkyVolumetric in _drawn:
		if volume.changed.is_connected(_on_clouds_changed):
			volume.changed.disconnect(_on_clouds_changed)
	_drawn = volumes
	for volume: SkyVolumetric in _drawn:
		volume.changed.connect(_on_clouds_changed)
	_on_clouds_changed()
	if is_inside_tree():
		update_configuration_warnings()


# The clouds changed: the march's shader if its uniforms changed, their values always.
func _on_clouds_changed() -> void:
	if _march_material == null:
		return
	_holds = _active(_drawn)
	var coded := _coded()
	var code := shader_code(coded)
	if _march_shader.code != code:
		_march_shader.code = code
		reset()
	var bottom := INF
	var top := -INF
	for i in coded.size():
		var volume := coded[i] as SkyVolumetric
		bottom = minf(bottom, volume.bottom)
		top = maxf(top, volume.bottom + volume.thickness)
		var p := SkyCloudPass.prefix_of(i)
		for property in volume._sky_uniforms():
			var value: Variant = volume.uniform_value(property)
			if value is Color:
				# As numbers, in linear light: a 2D shader turns a Color into linear light by itself in
				# Forward+ and Mobile, not in Compatibility; a Vector4 reaches it as it is everywhere.
				var linear := (value as Color).srgb_to_linear()
				value = Vector4(linear.r, linear.g, linear.b, linear.a)
			_march_material.set_shader_parameter(p + property, value)
	if not coded.is_empty():
		_resolve_material.set_shader_parameter(&"slab", Vector2(bottom, top))


# Each frame, after every node moved its camera and before the frame is drawn: the camera's
# matrices to the march and the buffer, the buffer to the globals.
func _before_draw() -> void:
	if _march == null or not is_inside_tree():
		return
	var view := _view_camera()
	var wanted := not _holds.is_empty() and view != null and view.projection == Camera3D.PROJECTION_PERSPECTIVE
	if Engine.is_editor_hint() and not preview_in_editor:
		wanted = false
	var screen := _screen_size(view)
	if screen.x < 2 or screen.y < 2:
		wanted = false
	_turn(wanted)
	if not wanted:
		return
	var divisor: int = [1, 2, 4][resolution]
	var size := Vector2i(maxi(screen.x / divisor, 2), maxi(screen.y / divisor, 2))
	var march_size := Vector2i((size.x + 1) / 2, (size.y + 1) / 2)
	if _resolve.size != size:
		_resolve.size = size
		_history.size = size
		_march.size = march_size
		reset()
	var place := view.global_transform
	var projection := view.get_camera_projection()
	if place.origin.distance_to(_last_at) > JUMP_M or projection != _last_projection:
		reset()
	_last_at = place.origin
	_last_projection = projection
	_frame += 1
	var offset: Vector2i = PATTERN[_frame % PATTERN.size()]
	var inverse := projection.inverse()
	var basis := place.basis.orthonormalized()
	_march_material.set_shader_parameter(&"skykit_buffer_inv_projection", inverse)
	_march_material.set_shader_parameter(&"skykit_buffer_basis", basis)
	_march_material.set_shader_parameter(&"skykit_buffer_camera", place.origin)
	_resolve_material.set_shader_parameter(&"inv_projection", inverse)
	_resolve_material.set_shader_parameter(&"basis", basis)
	_resolve_material.set_shader_parameter(&"camera", place.origin)
	_march_material.set_shader_parameter(&"skykit_buffer_size", Vector2(size))
	_march_material.set_shader_parameter(&"skykit_buffer_march_size", Vector2(march_size))
	_march_material.set_shader_parameter(&"skykit_buffer_offset", Vector2(offset))
	_march_material.set_shader_parameter(&"skykit_buffer_frame", float(_frame % 4096))
	_resolve_material.set_shader_parameter(&"size", Vector2(size))
	_resolve_material.set_shader_parameter(&"march_size", Vector2(march_size))
	_resolve_material.set_shader_parameter(&"offset", Vector2(offset))
	_resolve_material.set_shader_parameter(&"history_on", _since_start >= WARM_UP)
	_resolve_material.set_shader_parameter(&"previous_view_projection", _previous)
	# A flash lights the clouds for a few frames: no time to average it in.
	var flash: Vector4 = SkyGlobals.value(&"skykit_flash")
	_resolve_material.set_shader_parameter(&"blend", 1.0 if flash.w > 0.0 else BLEND)
	_previous = projection * Projection(place.affine_inverse())
	_since_start += 1
	var turned := Transform3D(basis.inverse(), Vector3.ZERO)
	SkyGlobals.write(&"skykit_cloud_buffer_view", projection * Projection(turned), _written)
	SkyGlobals.write(&"skykit_cloud_buffer_at", Vector4(place.origin.x, place.origin.y, place.origin.z, 1.0), _written)


# Draws the buffer, or stops: its viewports, and the globals that tell the sky and the pass.
func _turn(on: bool) -> void:
	if on == _on:
		return
	_on = on
	var mode := SubViewport.UPDATE_ALWAYS if on else SubViewport.UPDATE_DISABLED
	for viewport in [_march, _resolve, _history]:
		if viewport != null:
			(viewport as SubViewport).render_target_update_mode = mode
	if on:
		reset()
		SkyGlobals.write(&"skykit_cloud_buffer", _resolve.get_texture(), _written)
	else:
		SkyGlobals.write(&"skykit_cloud_buffer_at", Vector4.ZERO, _written)
		SkyGlobals.write(&"skykit_cloud_buffer", load(NO_CLOUDS), _written)


func _screen_size(view: Camera3D) -> Vector2i:
	if view == null:
		return Vector2i.ZERO
	return Vector2i(view.get_viewport().get_visible_rect().size)


# The decks of `volumes` that draw now: turned on, and marched in this renderer.
func _active(volumes: Array) -> Array:
	var out: Array = []
	for volume: SkyVolumetric in volumes:
		if volume != null and volume.enabled and volume._sky_runs_on(_renderer):
			out.append(volume)
	return out


# The decks its march is written for: those that draw now, or, with none, those turned on (it does
# not draw then, but keeps their numbers).
func _coded() -> Array:
	var out := _active(_drawn)
	if out.is_empty():
		for volume: SkyVolumetric in _drawn:
			if volume != null and volume.enabled:
				out.append(volume)
	return out


# The decks it should hold: its own, or the composer's.
func _wanted() -> Array:
	return [clouds] if clouds != null else _find_clouds()


func _find_clouds() -> Array:
	return SkyComposer.decks_in(_scene_root())


func _scene_root() -> Node:
	if not is_inside_tree():
		return null
	if Engine.is_editor_hint():
		return get_tree().edited_scene_root
	return get_tree().root


func _view_camera() -> Camera3D:
	if Engine.is_editor_hint():
		# Looked up by name: EditorInterface is not in an exported game.
		var editor := Engine.get_singleton(&"EditorInterface")
		if editor == null:
			return null
		var viewport: SubViewport = editor.call(&"get_editor_viewport_3d", 0)
		return viewport.get_camera_3d() if viewport != null else null
	if is_instance_valid(camera) and camera.is_inside_tree():
		return camera
	return get_viewport().get_camera_3d() if is_inside_tree() else null


static func _headless() -> bool:
	return DisplayServer.get_name() == "headless"
