@tool
@icon("res://addons/sky_kit/icons/sky_cloud_pass.svg")
class_name SkyCloudPass
extends Node
## Volumetric clouds in front of the world: mountains whose tops go into the clouds, a plane that
## flies through them, clouds between the camera and the far ground. The sky draws its SkyVolumetric
## decks over its background only; this draws the same clouds, with the same numbers, over
## everything else, so the two meet at every edge. Several decks are drawn in the order each ray
## meets them, as the sky does.
##
## One pass over the screen that reads its depth and marches the clouds from the camera to what each
## pixel shows (shaders/sky_cloud_pass.gdshaderinc). It writes its shader from the clouds' own
## uniforms and follows their changes. Drawn through the RenderingServer, so nothing is added to the
## scene, and it shows in the editor's 3D view too. Presentation only: with no display (a dedicated
## server) it draws nothing.
##
## It costs [member steps] per pixel and per deck where the world shows through the decks, at full
## resolution (a pass over the world has no half-resolution version); a pixel whose ray never meets a
## deck costs almost nothing. With a SkyCloudBuffer holding the same decks, a pixel whose world is
## past every deck reads the buffer instead (one read); the rest are marched.
## In Compatibility (the web's) it draws only when the clouds do ([member SkyVolumetric.on_compatibility]
## DRAW), with [member compatibility_steps]; with FALLBACK the sky shows 2D clouds and this draws
## nothing.
##
## It is drawn last among the transparent things, so glass, water and particles behind the clouds
## stay behind them (and, the other way, a cockpit's glass in front of them is covered too). The
## Environment's fog does not reach it: the clouds fade with their own distance (fade).

## How far around the camera the pass's box reaches (it moves with the camera, so it is never culled).
const FAR_M := 400000.0
## The prefix of the clouds' uniforms in the pass's shader: "cloud_" for the first deck, "cloud_2_"
## for the second and on.
const PREFIX := "cloud_"
const INCLUDE := "res://addons/sky_kit/shaders/sky_cloud_pass.gdshaderinc"

## The clouds it draws. Empty: every SkyVolumetric deck of a SkyComposer's recipe in the scene (the
## clouds the sky draws).
@export var clouds: SkyVolumetric:
	set(value):
		clouds = value
		if is_inside_tree():
			_use(_wanted())
## The camera the pass follows. Empty: the viewport's current camera.
@export var camera: Camera3D
## The visual layers the pass is drawn on: a camera whose cull mask leaves them out sees no clouds
## in front of the world.
@export_flags_3d_render var layers := 1:
	set(value):
		layers = value
		if _instance.is_valid():
			RenderingServer.instance_set_layer_mask(_instance, layers)
## Shows the pass in the editor's 3D view.
@export var preview_in_editor := true

@export_group("Cost")
## Steps along each view ray inside the clouds (clear air is crossed in longer steps). More is
## smoother and costs more (the pass marches every pixel that shows the world through the clouds).
@export_range(4, 256, 1) var steps := 64:
	set(value):
		steps = value
		_write_cost()
## Steps toward the light from each.
@export_range(1, 12, 1) var light_steps := 3:
	set(value):
		light_steps = value
		_write_cost()
## Steps along each view ray in Compatibility (the web's), where it draws only with the clouds'
## on_compatibility DRAW.
@export_range(4, 256, 1) var compatibility_steps := 16:
	set(value):
		compatibility_steps = value
		_write_cost()
## The steps show as a fine grain. On, the grain changes every frame, so a viewport with TAA or
## FSR 2 (Project Settings > Rendering > Anti Aliasing) averages it into smooth clouds; off, it
## stays still (better without them).
@export var vary_each_frame := false:
	set(value):
		vary_each_frame = value
		_write_cost()

var _material: ShaderMaterial
var _shader: Shader
# The decks drawn (SkyVolumetric). Untyped: in Godot 4.7.2 a typed array of a script class here
# keeps objects alive at exit once other scripts are loaded in a certain order.
var _drawn: Array = []
var _instance := RID()
var _quad: QuadMesh
var _scenario := RID()
var _at := Vector3.INF
var _shown := false
var _looked := -1000
var _renderer := RenderingServer.get_current_rendering_method()
var _buffer: SkyCloudBuffer
var _reads_buffer := false


func _enter_tree() -> void:
	SkyGlobals.declare()
	if _material == null:
		_shader = Shader.new()
		_material = ShaderMaterial.new()
		_material.shader = _shader
		# Last among the transparent things: what is behind the clouds stays behind them.
		_material.render_priority = Material.RENDER_PRIORITY_MAX
	_looked = -1000
	_use(_wanted())
	_make_instance()


func _exit_tree() -> void:
	_free_instance()


func _process(_delta: float) -> void:
	var frame := Engine.get_process_frames()
	if frame - _looked >= 30:
		# The composer's recipe may change, a SkyCloudBuffer come or go: look again now and then.
		_looked = frame
		if clouds == null:
			_use(_find_clouds())
		_buffer = _find_buffer()
	var view := _view_camera()
	_follow(view)
	_show(_draws())
	# is_instance_valid: a buffer freed since the last look.
	_read_buffer(is_instance_valid(_buffer) and _buffer.is_drawing() and _buffer.drawn_clouds() == _drawn)


## The decks it draws now (SkyVolumetric): [member clouds], or the ones it found in a SkyComposer's
## recipe.
func drawn_clouds() -> Array:
	return _drawn


## Whether the pass draws now: with clouds that draw in this renderer.
func is_drawing() -> bool:
	return _shown


## The pass's material (its shader written from the clouds' uniforms).
func material() -> ShaderMaterial:
	return _material


## The shader a pass writes for [param volumes] (the decks, in any order): their uniforms (prefix
## [constant PREFIX], then "cloud_2_" and on) and the calls to sky_cloud_pass.gdshaderinc, in the
## order each ray meets the decks. None: a shader that draws nothing. [param volumes] holds
## SkyVolumetric (an untyped Array: in Godot 4.7.2 a static function whose parameter is a typed array
## of a script class keeps objects alive at exit once another script calls it).
static func shader_code(volumes: Array) -> String:
	var lines := PackedStringArray()
	lines.append("// Written by a SkyCloudPass from its SkyVolumetric decks: the sky's clouds, in front of the world.")
	lines.append("shader_type spatial;")
	lines.append("render_mode unshaded, fog_disabled, depth_test_disabled, depth_draw_never, cull_disabled,")
	lines.append("\t\tshadows_disabled, blend_mix;")
	lines.append("")
	lines.append('#include "%s"' % INCLUDE)
	lines.append("")
	var code := PackedStringArray()
	for i in volumes.size():
		var volume := volumes[i] as SkyVolumetric
		for property in volume._sky_uniforms():
			lines.append(volume.uniform_line(property, prefix_of(i)))
		lines.append("")
		# A spatial shader gets its colours in linear light already, in every renderer.
		code.append(volume.volume_code(prefix_of(i), false))
	lines.append("void vertex() {")
	lines.append("\t// The quad (2 x 2) covers the whole screen, whatever the camera.")
	lines.append("\tPOSITION = vec4(VERTEX.xy, 0.5, 1.0);")
	lines.append("}")
	lines.append("")
	lines.append("void fragment() {")
	if volumes.is_empty():
		lines.append("\tdiscard;")
		lines.append("}")
		return "\n".join(lines) + "\n"
	lines.append("\tvec3 camera;")
	lines.append("\tvec3 dir;")
	lines.append("\tfloat reach;")
	lines.append(
		"\tif (!skykit_cloud_pass_ray(SCREEN_UV, INV_PROJECTION_MATRIX, INV_VIEW_MATRIX, camera, dir, reach)) {"
	)
	lines.append("\t\tdiscard;")
	lines.append("\t}")
	var wheres := PackedStringArray()
	for i in volumes.size():
		lines.append("\tSkyVolume deck_%d = %s;" % [i + 1, code[i]])
		wheres.append("skykit_cloud_pass_where(camera, dir, reach, deck_%d)" % (i + 1))
	var where := wheres[0]
	for k in range(1, wheres.size()):
		where = "max(%s, %s)" % [where, wheres[k]]
	lines.append(
		"\t// 0: no deck on this ray; 1: the surface is past every deck (a SkyCloudBuffer holds them); 2: march."
	)
	lines.append("\tint where = %s;" % where)
	lines.append("\tif (where == 0) {")
	lines.append("\t\tdiscard;")
	lines.append("\t}")
	lines.append("\tvec4 clouds = vec4(0.0);")
	lines.append("\tif (where == 2 || !skykit_cloud_pass_buffer || !skykit_cloud_buffer_read(dir, camera, clouds)) {")
	var call := (
		"clouds = skykit_volume_under(clouds, skykit_cloud_pass(camera, dir, reach, FRAGCOORD.xy, VIEWPORT_SIZE, "
		+ "TIME, INV_PROJECTION_MATRIX, %snoise, deck_%d));"
	)
	# Front to back, so a deck behind one that already covers the pixel is not marched: looking up
	# the lowest deck is in front, looking down the highest.
	var order := SkyRecipe.top_down(volumes)
	order.reverse()
	var indent := "\t\t"
	if volumes.size() > 1:
		lines.append("\t\tif (dir.y >= 0.0) {")
		indent = "\t\t\t"
	_append_front_to_back(lines, indent, order, call)
	if volumes.size() > 1:
		lines.append("\t\t} else {")
		order.reverse()
		_append_front_to_back(lines, indent, order, call)
		lines.append("\t\t}")
	lines.append("\t}")
	lines.append("\tif (clouds.a < 0.002) {")
	lines.append("\t\tdiscard;")
	lines.append("\t}")
	lines.append("\t// Unpremultiplied: Compatibility tonemaps each material's colour.")
	lines.append("\tALBEDO = skykit_cloud_pass_albedo(clouds.rgb / clouds.a);")
	lines.append("\tALPHA = clouds.a;")
	lines.append("}")
	return "\n".join(lines) + "\n"


# The decks' calls in `order`, front first; each after the first only while the pixel is not covered.
static func _append_front_to_back(lines: PackedStringArray, indent: String, order: Array[int], call: String) -> void:
	for k in order.size():
		var i := order[k]
		var line := call % [prefix_of(i), i + 1]
		lines.append(indent + (line if k == 0 else "if (clouds.a < 0.995) {\n%s\t%s\n%s}" % [indent, line, indent]))


## The prefix of the uniforms of the deck at [param index] in the pass's shader.
static func prefix_of(index: int) -> String:
	return PREFIX if index == 0 else "%s%d_" % [PREFIX, index + 1]


func _get_configuration_warnings() -> PackedStringArray:
	var out := PackedStringArray()
	var drawn := _drawn if not _drawn.is_empty() else _wanted()
	if drawn.is_empty():
		out.append("No volumetric clouds to draw: set 'clouds', or give a SkyComposer's recipe a SkyVolumetric.")
		return out
	if _active(drawn).is_empty():
		var on := 0
		for volume: SkyVolumetric in drawn:
			on += 1 if volume.enabled else 0
		if on == 0:
			out.append("The clouds are turned off (their 'enabled'): the pass draws nothing.")
		elif _renderer == "gl_compatibility":
			var why := "In Compatibility these clouds give way to 2D clouds (their on_compatibility is FALLBACK),"
			out.append(why + " so the pass draws nothing. DRAW marches them here too (costly).")
	var root := _scene_root()
	if root != null:
		for node in root.find_children("*", "SkyCloudPass", true, false):
			if node == self:
				continue
			var theirs := (node as SkyCloudPass).drawn_clouds()
			var shared := false
			for volume: SkyVolumetric in drawn:
				shared = shared or volume in theirs
			if shared:
				out.append("Another SkyCloudPass (%s) draws the same clouds: keep one." % node.name)
				break
	return out


func _draws() -> bool:
	if not _instance.is_valid():
		return false
	if Engine.is_editor_hint() and not preview_in_editor:
		return false
	return not _active(_drawn).is_empty()


# The decks of `volumes` that draw now: turned on, and marched in this renderer.
func _active(volumes: Array) -> Array:
	var out: Array = []
	for volume: SkyVolumetric in volumes:
		if volume != null and volume.enabled and volume._sky_runs_on(_renderer):
			out.append(volume)
	return out


# The decks its shader is written for: those that draw now, or, with none, those turned on (it is
# not drawn then, but keeps their numbers).
func _coded() -> Array:
	var out := _active(_drawn)
	if out.is_empty():
		for volume: SkyVolumetric in _drawn:
			if volume.enabled:
				out.append(volume)
	return out


# The decks it should draw: its own, or the composer's.
func _wanted() -> Array:
	return [clouds] if clouds != null else _find_clouds()


func _use(volumes: Array) -> void:
	if volumes == _drawn and (_shader == null or not _shader.code.is_empty()):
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


# The clouds changed: their shader if its uniforms changed (a deck turned on or off, the cover's
# source), their values always.
func _on_clouds_changed() -> void:
	if _material == null:
		return
	var active := _coded()
	var code := shader_code(active)
	if _shader.code != code:
		_shader.code = code
	for i in active.size():
		var volume := active[i] as SkyVolumetric
		for property in volume._sky_uniforms():
			_material.set_shader_parameter(prefix_of(i) + property, volume.uniform_value(property))
	_write_cost()


# A SkyCloudBuffer that holds these same decks: read it where the world is past them.
func _read_buffer(reads: bool) -> void:
	if reads == _reads_buffer or _material == null:
		return
	_reads_buffer = reads
	_material.set_shader_parameter(&"skykit_cloud_pass_buffer", reads)


func _find_buffer() -> SkyCloudBuffer:
	if not is_inside_tree():
		return null
	return get_tree().get_first_node_in_group(SkyCloudBuffer.GROUP) as SkyCloudBuffer


func _write_cost() -> void:
	if _material == null:
		return
	_material.set_shader_parameter(&"skykit_cloud_pass_steps", steps)
	_material.set_shader_parameter(&"skykit_cloud_pass_light_steps", light_steps)
	_material.set_shader_parameter(&"skykit_cloud_pass_compatibility_steps", compatibility_steps)
	_material.set_shader_parameter(&"skykit_cloud_pass_vary", vary_each_frame)
	_material.set_shader_parameter(&"skykit_cloud_pass_buffer", _reads_buffer)


func _find_clouds() -> Array:
	return SkyComposer.decks_in(_scene_root())


func _scene_root() -> Node:
	if not is_inside_tree():
		return null
	if Engine.is_editor_hint():
		return get_tree().edited_scene_root
	return get_tree().root


func _show(draws: bool) -> void:
	if draws == _shown or not _instance.is_valid():
		return
	_shown = draws
	RenderingServer.instance_set_visible(_instance, draws)


func _make_instance() -> void:
	if _instance.is_valid() or _headless():
		return
	var world := _world_of(_view_camera())
	if world == null:
		return
	_quad = QuadMesh.new()
	_quad.size = Vector2(2.0, 2.0)
	_scenario = world.scenario
	_at = Vector3.INF
	_instance = RenderingServer.instance_create2(_quad.get_rid(), _scenario)
	RenderingServer.instance_geometry_set_material_override(_instance, _material.get_rid())
	# A box around the camera (_follow moves it there): never culled, and the camera's layers still
	# count.
	RenderingServer.instance_set_custom_aabb(_instance, AABB(Vector3.ONE * -FAR_M, Vector3.ONE * 2.0 * FAR_M))
	RenderingServer.instance_geometry_set_cast_shadows_setting(_instance, RenderingServer.SHADOW_CASTING_SETTING_OFF)
	RenderingServer.instance_set_layer_mask(_instance, layers)
	RenderingServer.instance_set_visible(_instance, false)
	_shown = false


func _free_instance() -> void:
	if _instance.is_valid():
		RenderingServer.free_rid(_instance)
	_instance = RID()
	_scenario = RID()
	_shown = false


# The pass goes where the view is: into its world and its box around the camera.
func _follow(view: Camera3D) -> void:
	if not _instance.is_valid():
		_make_instance()
		if not _instance.is_valid():
			return
	var world := _world_of(view)
	if world != null and world.scenario != _scenario:
		_scenario = world.scenario
		RenderingServer.instance_set_scenario(_instance, _scenario)
	var at := view.global_position if view != null else Vector3.ZERO
	if at != _at:
		_at = at
		RenderingServer.instance_set_transform(_instance, Transform3D(Basis.IDENTITY, at))


func _world_of(view: Camera3D) -> World3D:
	var world := view.get_world_3d() if view != null else null
	if world == null and is_inside_tree():
		world = get_viewport().find_world_3d()
	return world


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
