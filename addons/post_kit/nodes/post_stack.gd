@tool
@icon("res://addons/post_kit/icons/post_stack.svg")
class_name PostStack
extends Node
## Post-process for a 3D view that works in every renderer, the web's Compatibility included. One
## full-screen pass (shaders/post.gdshader) draws every effect with a switch each: soft far depth of
## field, radial speed blur, glare, shockwaves (rings, lens pulse, colour fringes), god rays, ambient
## occlusion and the lens (vignette, fringes). Full-screen passes do not chain in Godot (they all
## read the same copy of the screen), so it is one shader.
##
## Which effects run is [member preset]; how they look is [member look] (this node draws a copy,
## [method material]). Feed it: [member speed_amount] for the speed blur, [member sun] for the god
## rays, [method fire] for the kicks. The pass is drawn with the RenderingServer, so nothing is
## added to the scene, and it shows in the editor's 3D view too. It hides when nothing would draw.
## Presentation only: with no display (a dedicated server) it draws nothing.

## The effects, as [method set_effect] and [method is_on] take them.
enum Effect {
	DOF,  ## Soft blur of the far background.
	SPEED_BLUR,  ## Radial blur toward where the view is heading.
	GLARE,  ## Streaks on the brightest pixels.
	SHOCKWAVES,  ## The rings, lens pulse and fringes of fire().
	GOD_RAYS,  ## Light shafts from the sun.
	AO,  ## Contact darkening where things meet.
	LENS,  ## Vignette and steady colour fringes.
}

## The shader switch of each effect, in Effect order.
const SWITCHES: Array[StringName] = [
	&"dof_on", &"speed_blur_on", &"glare_on", &"shockwaves_on", &"rays_on", &"ao_on", &"lens_on"
]
## The uniforms this node writes (post_feed.gdshaderinc): a look's own values for them are not used.
const FED: Array[StringName] = [
	&"dof_on",
	&"speed_blur_on",
	&"glare_on",
	&"shockwaves_on",
	&"rays_on",
	&"ao_on",
	&"lens_on",
	&"rings",
	&"lens_pulse",
	&"kick_fringe_px",
	&"sun_screen",
	&"rays_color",
	&"speed_blur",
	&"vanishing_point",
	&"display_tonemapper",
	&"display_params",
	&"display_exposure",
	&"display_cap",
]
## The look a stack draws with when it has none.
const DEFAULT_LOOK := preload("res://addons/post_kit/looks/default.tres")
## The kick fire() plays when it gets none and the stack has none.
const DEFAULT_KICK := preload("res://addons/post_kit/kicks/blast.tres")
## How far toward the sun (or the heading) a point is projected to find it on the screen, and how far
## around the camera the pass's box reaches (it moves with the camera, so it is never culled).
const FAR_M := 10000.0
## The smallest speed_amount that draws.
const AMOUNT_EPSILON := 0.002
## Where the sun is written when it is not on the screen.
const NO_SUN := Vector3(0.5, -0.2, 0.0)
## display_tonemapper when the tonemapper runs after the scene.
const TONEMAP_AFTER := -1

## Which effects run (a copy is read, so [method set_effect] never writes the file). Empty: every
## effect. [code]presets/[/code] has low, medium and high. A switch changed in the preset (in the
## inspector too) reaches the pass at once, and like a new preset it resets [method set_effect].
@export var preset: PostPreset:
	set(value):
		if preset != null and preset.changed.is_connected(_use_preset):
			preset.changed.disconnect(_use_preset)
		preset = value
		if preset != null:
			preset.changed.connect(_use_preset)
		_use_preset()
## How the effects look: a ShaderMaterial with post.gdshader ([code]looks/[/code]). Empty:
## looks/default.tres. This node draws a copy of it; [method material] gives that copy.
@export var look: ShaderMaterial:
	set(value):
		look = value
		_make_material()
		update_configuration_warnings()
## The kick [method fire] plays when it gets none. Empty: kicks/blast.tres.
@export var kick: PostKick
## The camera the effects are for: it places the sun, the vanishing point and fire()'s point on the
## screen. Empty: the viewport's current camera.
@export var camera: Camera3D
## The visual layers the pass is drawn on. Another camera of the same world (a minimap, a mirror)
## whose cull mask leaves them out gets no post-process.
@export_flags_3d_render var layers: int = 1:
	set(value):
		layers = value
		if _instance.is_valid():
			RenderingServer.instance_set_layer_mask(_instance, layers)
## Shows the effects in the editor's 3D view.
@export var preview_in_editor: bool = true
## Plays the kick in the middle of the editor's 3D view (nothing is saved).
@export_tool_button("Fire a kick", "Play") var fire_button: Callable = _fire_in_editor

@export_group("Speed blur")
## How strong the speed blur is now: 0 none, 1 the look's full streaks. Feed it from the speed.
@export_range(0.0, 1.0, 0.01) var speed_amount: float = 0.0:
	set(value):
		speed_amount = clampf(value, 0.0, 1.0)
## Where the view is heading, in the world: the streaks point at it. Zero: where the camera looks.
@export var speed_heading: Vector3 = Vector3.ZERO

@export_group("God rays")
## The light the shafts come from (its -Z is where its light goes). Empty or hidden: no shafts.
@export var sun: DirectionalLight3D:
	set(value):
		sun = value
		update_configuration_warnings()
## Multiplies the sun's light colour for the shafts.
@export var rays_tint: Color = Color.WHITE
## How strong the shafts are now, times the look's rays_strength (a day cycle lowers it at noon).
@export_range(0.0, 4.0, 0.05, "suffix:x") var rays_scale: float = 1.0
## How far off the screen the sun can be and still cast shafts, as a share of the screen.
@export_range(0.0, 1.0, 0.01, "suffix:screens") var rays_offscreen_margin: float = 0.35

## The kicks on the screen (the core): [method fire] feeds it, the pass draws it.
var waves := PostWaves.new()

var _material: ShaderMaterial
var _on: Array[bool] = _all_on()
var _fed: Dictionary = {}
var _look_uniforms: Array[StringName] = []
var _instance := RID()
var _quad: QuadMesh
var _scenario := RID()
var _at := Vector3.INF
var _shown := false
var _warm := true
var _rings_live := false
# The renderer the game runs with ("gl_compatibility", "mobile" or "forward_plus").
var _renderer := RenderingServer.get_current_rendering_method()
var _compatibility := _renderer == "gl_compatibility"


func _enter_tree() -> void:
	if _material == null:
		_make_material()
	_make_instance()
	_warm = true


func _exit_tree() -> void:
	_free_instance()


func _ready() -> void:
	if not Engine.is_editor_hint() and _headless():
		set_process(false)


func _process(delta: float) -> void:
	if _material == null:
		return
	if Engine.is_editor_hint():
		_sync_look()
	var view := _view_camera()
	_follow(view)
	# The kicks as they are now, then aged: one fired this frame is drawn from its start.
	_write_waves()
	if _on[Effect.GOD_RAYS]:
		_write_sun(view)
	if _on[Effect.SPEED_BLUR]:
		_write_speed(view)
	_write_display(view)
	_show(_draws())
	waves.step(delta)


func _get_configuration_warnings() -> PackedStringArray:
	var out := PackedStringArray()
	if _material != null and not _has_feed(_material.shader):
		out.append("The look needs PostKit's post.gdshader (or a copy of it with the same uniforms).")
	if _on[Effect.GOD_RAYS] and not is_instance_valid(sun):
		var rays := "God rays are on, but there is no sun: set 'sun' to the DirectionalLight3D"
		out.append(rays + " (or turn god_rays off in the preset).")
	return out


## Plays [param kind] (or [member kick]) at the world point [param at]: a ring from where it is on
## the screen (none when it is behind the camera, or too far off the screen for the ring to reach
## it), and the kind's lens pulse and colour fringes.
## [param strength] scales it (1 = as authored).
func fire(at: Vector3, strength: float = 1.0, kind: PostKick = null) -> void:
	var played := _kick_for(kind)
	var view := _view_camera()
	var center := Vector2.INF
	if view != null and not view.is_position_behind(at):
		var size := _size_of(view).max(Vector2.ONE)
		center = view.unproject_position(at) / size
		# A ring that could never reach the screen takes no slot (the pulse and fringes still play).
		var reach := Vector2(played.ring_radius * size.y / size.x, played.ring_radius)
		var inside := center.x >= -reach.x and center.y >= -reach.y
		if not (inside and center.x <= 1.0 + reach.x and center.y <= 1.0 + reach.y):
			center = Vector2.INF
	_fire(center, strength, played)


## Plays [param kind] (or [member kick]) at a point of the screen, in viewport pixels: a hit on
## the HUD, the middle of the screen.
func fire_on_screen(screen_px: Vector2, strength: float = 1.0, kind: PostKick = null) -> void:
	var view := _view_camera()
	var size := _size_of(view) if view != null else Vector2.ZERO
	if size.x <= 0.0 or size.y <= 0.0:
		size = get_viewport().get_visible_rect().size if is_inside_tree() else Vector2.ONE
	_fire(screen_px / size.max(Vector2.ONE), strength, _kick_for(kind))


## Turns [param effect] on or off for this stack, over its preset (a new preset resets it). Turning
## the shockwaves off ends the kicks on the screen.
func set_effect(effect: Effect, on: bool) -> void:
	_on[effect] = on
	if effect == Effect.SHOCKWAVES and not on:
		waves.clear()
	_write_switches()
	update_configuration_warnings()


## True when [param effect] runs on this stack now.
func is_on(effect: Effect) -> bool:
	return _on[effect]


## Ends every kick on the screen at once.
func clear() -> void:
	waves.clear()


## The ShaderMaterial the pass draws with: a copy of [member look] (made when the look is set, or
## here the first time). Change a look value of this stack at runtime here (a day cycle tinting the
## glare).
func material() -> ShaderMaterial:
	if _material == null:
		_make_material()
	return _material


func _kick_for(kind: PostKick) -> PostKick:
	return kind if kind != null else kick if kick != null else DEFAULT_KICK


func _fire(center: Vector2, strength: float, played: PostKick) -> void:
	if not _on[Effect.SHOCKWAVES]:
		return
	waves.fire(center, strength, played)


func _fire_in_editor() -> void:
	_fire(Vector2(0.5, 0.5), 1.0, _kick_for(null))


func _use_preset() -> void:
	_on = preset.switches() if preset != null else _all_on()
	if not _on[Effect.SHOCKWAVES]:
		waves.clear()
	_write_switches()
	update_configuration_warnings()


func _make_material() -> void:
	var source := look if look != null else DEFAULT_LOOK
	_material = source.duplicate() as ShaderMaterial
	# Last among the transparent things, whatever the look's file says.
	_material.render_priority = Material.RENDER_PRIORITY_MAX
	_fed.clear()
	_look_uniforms.clear()
	if _material.shader != null:
		for info in _material.shader.get_shader_uniform_list():
			var name: StringName = info["name"]
			if not FED.has(name):
				_look_uniforms.append(name)
	_write_switches()
	if _instance.is_valid():
		RenderingServer.instance_geometry_set_material_override(_instance, _material.get_rid())


# In the editor, the look's file is the one being tuned: its values reach the copy as they change.
func _sync_look() -> void:
	var source := look if look != null else DEFAULT_LOOK
	if source.shader != _material.shader:
		_make_material()
		return
	for name in _look_uniforms:
		var value: Variant = source.get_shader_parameter(name)
		if _material.get_shader_parameter(name) != value:
			_material.set_shader_parameter(name, value)


func _write_switches() -> void:
	if _material == null:
		return
	for effect: int in Effect.values():
		_feed(SWITCHES[effect], _on[effect])


func _feed(name: StringName, value: Variant) -> void:
	if _fed.has(name) and _fed[name] == value:
		return
	_fed[name] = value
	_material.set_shader_parameter(name, value)


# The sun on the screen (UV and how visible) and the shafts' colour, linear.
func _write_sun(view: Camera3D) -> void:
	var shown := is_instance_valid(sun) and sun.is_inside_tree() and sun.is_visible_in_tree()
	var at := NO_SUN
	var color := Color.BLACK
	if shown and view != null:
		at = _sun_on_screen(view, sun.global_basis.z, rays_offscreen_margin)
		color = sun.light_color.srgb_to_linear() * rays_tint.srgb_to_linear() * rays_scale
	_feed(&"sun_screen", at)
	_feed(&"rays_color", Vector3(color.r, color.g, color.b))


# How strong the speed blur is, and where the view is heading on the screen.
func _write_speed(view: Camera3D) -> void:
	_feed(&"speed_blur", speed_amount)
	if speed_amount <= AMOUNT_EPSILON or view == null:
		return
	_feed(&"vanishing_point", _heading_on_screen(view, speed_heading))


# How the screen shows the scene. Compatibility (post_display.gdshaderinc), as Godot 4.7's GLES3
# renderer sets it up: the tonemapper runs in the scene unless glow, SSAO, adjustments, a canvas
# background or 3D scaling move it after. And in every renderer, the most light the screen keeps.
func _write_display(view: Camera3D) -> void:
	var env := _environment_of(view)
	var viewport: Viewport = null
	if view != null:
		viewport = view.get_viewport()
	elif is_inside_tree():
		viewport = get_viewport()
	var tonemapper := Environment.TONE_MAPPER_LINEAR
	var params := Vector4.ZERO
	var exposure := 1.0
	if env != null:
		# Never 0 (a fade to black): the pass divides by it.
		exposure = maxf(env.tonemap_exposure, 0.0001)
		var scaled := viewport != null and not is_equal_approx(viewport.scaling_3d_scale, 1.0)
		var canvas := env.background_mode == Environment.BG_CANVAS
		canvas = canvas and env.tonemap_mode != Environment.TONE_MAPPER_LINEAR
		if env.glow_enabled or env.ssao_enabled or env.adjustment_enabled or scaled or canvas:
			tonemapper = TONEMAP_AFTER
		else:
			tonemapper = env.tonemap_mode
			params = _tonemap_params(env)
	_feed(&"display_tonemapper", tonemapper)
	_feed(&"display_params", params)
	_feed(&"display_exposure", exposure)
	_feed(&"display_cap", _display_cap(_renderer, tonemapper, env, viewport))


func _draws() -> bool:
	if Engine.is_editor_hint() and not preview_in_editor:
		return false
	if _warm:
		# The first frame always draws, so the shader is ready before a kick needs it.
		_warm = false
		return true
	var always := _on[Effect.DOF] or _on[Effect.GLARE] or _on[Effect.AO] or _on[Effect.LENS]
	always = always or (_on[Effect.GOD_RAYS] and is_instance_valid(sun))
	var fed := _on[Effect.SHOCKWAVES] and waves.is_active()
	fed = fed or (_on[Effect.SPEED_BLUR] and speed_amount > AMOUNT_EPSILON)
	return always or fed


func _show(draws: bool) -> void:
	if draws == _shown or not _instance.is_valid():
		return
	_shown = draws
	RenderingServer.instance_set_visible(_instance, draws)


func _make_instance() -> void:
	if _instance.is_valid() or _headless() or _material == null:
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
	# count (ignoring culling would draw it for every camera, whatever its cull mask).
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


# The pass goes where the view is: into its world (a camera in a SubViewport with a world of its
# own, a camera set at runtime), and its box around the camera, so it is drawn far from the origin.
func _follow(view: Camera3D) -> void:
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


func _write_waves() -> void:
	var live := waves.is_active()
	# No array a frame while no kick plays: the empty rings are written once, when the last one ends.
	if live or _rings_live:
		_feed(&"rings", waves.rings())
	_rings_live = live
	_feed(&"lens_pulse", waves.lens())
	_feed(&"kick_fringe_px", waves.fringe_px())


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


static func _size_of(view: Camera3D) -> Vector2:
	return view.get_viewport().get_visible_rect().size


# The sun on the screen: UV, and how visible its shafts are (0 behind the camera or far off the
# screen). toward_light points at the sun (a DirectionalLight3D's +Z).
static func _sun_on_screen(view: Camera3D, toward_light: Vector3, margin: float) -> Vector3:
	var toward := toward_light.normalized()
	var at := view.global_position + toward * FAR_M
	if view.is_position_behind(at):
		return NO_SUN
	var uv := view.unproject_position(at) / _size_of(view)
	var outside := maxf(maxf(-uv.x, uv.x - 1.0), maxf(-uv.y, uv.y - 1.0))
	var fade := 1.0 - smoothstep(0.0, maxf(margin, 0.001), maxf(outside, 0.0))
	# It also fades as the sun nears the camera's side.
	fade *= smoothstep(0.0, 0.25, toward.dot(-view.global_basis.z))
	return Vector3(uv.x, uv.y, fade)


# Where the view is heading on the screen (UV): the point straight along heading (or where the
# camera looks, for zero); moving backward, the point it moves away from.
static func _heading_on_screen(view: Camera3D, heading: Vector3) -> Vector2:
	var toward := heading.normalized() if heading.length_squared() > 0.0 else -view.global_basis.z
	var at := view.global_position + toward * FAR_M
	if view.is_position_behind(at):
		at = view.global_position - toward * FAR_M
	if view.is_position_behind(at):
		return Vector2(0.5, 0.5)
	return view.unproject_position(at) / _size_of(view)


# The most light the screen keeps (post_feed.gdshaderinc's display_cap), as Godot 4.7 stores it:
# Compatibility's screen is display colour when the scene tonemaps (light over 1 only with the linear
# tonemapper and HDR 2D); after the scene it is capped at 1 unless HDR 2D or glow on its 10-bit screen
# give it room (a transparent background is 8-bit). Mobile keeps light up to 2 without HDR 2D.
static func _display_cap(renderer: String, tonemapper: int, env: Environment, viewport: Viewport) -> float:
	var hdr := viewport != null and viewport.use_hdr_2d
	if renderer == "mobile":
		return 0.0 if hdr else 2.0
	if renderer != "gl_compatibility":
		return 0.0
	if tonemapper != TONEMAP_AFTER:
		return 0.0 if hdr and tonemapper == Environment.TONE_MAPPER_LINEAR else 1.0
	var glow := env != null and env.glow_enabled and not (viewport != null and viewport.transparent_bg)
	return 0.0 if hdr or glow else 1.0


# The Environment a camera renders with: its own, else its world's, else the world's fallback.
static func _environment_of(view: Camera3D) -> Environment:
	if view == null:
		return null
	if view.environment != null:
		return view.environment
	var world := view.get_world_3d()
	if world == null:
		return null
	return world.environment if world.environment != null else world.fallback_environment


# The tonemapper's parameters as Godot 4.7 computes them (environment_storage.cpp), for SDR.
static func _tonemap_params(env: Environment) -> Vector4:
	match env.tonemap_mode:
		Environment.TONE_MAPPER_REINHARDT:
			var white := maxf(1.0, env.tonemap_white)
			return Vector4(white * white, 0.0, 0.0, 0.0)
		Environment.TONE_MAPPER_FILMIC:
			var w := maxf(1.0, env.tonemap_white)
			return Vector4((w * (0.88 * w + 0.06) + 0.002) / (w * (0.88 * w + 0.6) + 0.06) - 1.0 / 30.0, 0.0, 0.0, 0.0)
		Environment.TONE_MAPPER_ACES:
			var w := maxf(1.0, env.tonemap_white) * 1.8
			return Vector4(
				(w * (w + 0.0245786) - 0.000090537) / (w * (0.983729 * w + 0.432951) + 0.238081), 0.0, 0.0, 0.0
			)
		Environment.TONE_MAPPER_AGX:
			var contrast := env.tonemap_agx_contrast
			var toe := (1.0 / 0.18 - 1.0) * pow(0.18, contrast)
			var denominator := pow(0.18, contrast) + toe
			var slope := contrast * pow(0.18, contrast - 1.0) * toe / (denominator * denominator)
			var shoulder := maxf(2.0, env.tonemap_agx_white) - 0.18
			return Vector4(contrast, toe, slope, shoulder * shoulder / 0.82 * slope)
	return Vector4.ZERO


static func _has_feed(shader: Shader) -> bool:
	if shader == null:
		return false
	var names: Array[StringName] = []
	for info in shader.get_shader_uniform_list():
		names.append(info["name"])
	for name in FED:
		if not names.has(name):
			return false
	return true


static func _all_on() -> Array[bool]:
	return [true, true, true, true, true, true, true]


static func _headless() -> bool:
	return DisplayServer.get_name() == "headless"
