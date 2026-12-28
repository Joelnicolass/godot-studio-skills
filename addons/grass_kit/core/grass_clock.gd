class_name GrassClock
extends RefCounted

## The TIME of the shaders, known by the scripts. The wind needs it to tell the renderer where each blade
## and each leaf was a frame ago (motion vectors), so TAA, FSR 2 and MetalFX keep them sharp instead of
## leaving a trail: Godot remembers the TIME of the last frame, and not the global uniforms. GrassWind
## uses it; a game does not need to.
##
## Godot does not tell TIME to the scripts. It is read once, from a picture of a few pixels that a shader
## paints with it, and from then on it is counted: TIME grows by the frame's delta in each frame that is
## drawn. A frame so slow that Godot cuts its delta short makes it read it again. Until it is known,
## with no display and outside Forward+, the wind blows the same with no motion vectors.

const _ROLLOVER := "rendering/limits/time/time_rollover_secs"
# TIME in the three bytes of a pixel, in shares of the time it takes to start over.
const _PICTURE := """shader_type canvas_item;
uniform float rollover;
void fragment() {
	float left = clamp(TIME / rollover, 0.0, 0.9999999) * 256.0;
	float high = floor(left);
	left = (left - high) * 256.0;
	float middle = floor(left);
	COLOR = vec4(vec3(high, middle, floor((left - middle) * 256.0)) / 255.0, 1.0);
}"""

## TIME in the frame that is drawn next, in seconds. Negative: not known yet.
static var time := -1.0
## The seconds that the deltas missed, for the wind to go on from there. Only in the frame after it was read again.
static var missed := 0.0

static var _is_running := false
static var _is_reading := false
static var _drawn_at_usec := 0
static var _counted_frame := -1
static var _flow := Vector2.ZERO
static var _flow_frame := -1


## The pattern of the wind goes `velocity` (m/s) in this frame. In a frame when nobody says so (a paused
## game, a field that left) it stands still.
static func flow(velocity: Vector2) -> void:
	_flow = velocity
	_flow_frame = Engine.get_process_frames()
	if not _is_running and _is_needed():
		_is_running = true
		RenderingServer.frame_pre_draw.connect(_before_draw)
		_read_time()


## Only Forward+ has smoothing that looks at the frame before: the web and Mobile have nothing to tell it to.
static func _is_needed() -> bool:
	return DisplayServer.get_name() != "headless" and RenderingServer.get_current_rendering_method() == "forward_plus"


static func _before_draw() -> void:
	var frame := Engine.get_process_frames()
	var rollover: float = ProjectSettings.get_setting(_ROLLOVER, 3600.0)
	if time >= 0.0 and frame != _counted_frame:
		var tree := Engine.get_main_loop() as SceneTree
		time = fmod(time + tree.root.get_process_delta_time(), rollover)
	_counted_frame = frame
	missed = 0.0
	# Past these steps of physics, Godot cuts the delta short.
	var longest := float(Engine.max_physics_steps_per_frame) / Engine.physics_ticks_per_second
	var now := Time.get_ticks_usec()
	if time >= 0.0 and now - _drawn_at_usec > longest * 0.9e6:
		_read_time()
	_drawn_at_usec = now
	var is_blowing := time >= 0.0 and _flow_frame == frame
	RenderingServer.global_shader_parameter_set(
		&"grasskit_wind_flow", Vector4(_flow.x, _flow.y, time, rollover) if is_blowing else Vector4.ZERO
	)


static func _read_time() -> void:
	if _is_reading:
		return
	_is_reading = true
	var rollover: float = ProjectSettings.get_setting(_ROLLOVER, 3600.0)
	var shader := RenderingServer.shader_create()
	RenderingServer.shader_set_code(shader, _PICTURE)
	var material := RenderingServer.material_create()
	RenderingServer.material_set_shader(material, shader)
	RenderingServer.material_set_param(material, &"rollover", rollover)
	var viewport := RenderingServer.viewport_create()
	RenderingServer.viewport_set_size(viewport, 2, 2)
	RenderingServer.viewport_set_active(viewport, true)
	RenderingServer.viewport_set_update_mode(viewport, RenderingServer.VIEWPORT_UPDATE_ALWAYS)
	var canvas := RenderingServer.canvas_create()
	RenderingServer.viewport_attach_canvas(viewport, canvas)
	var item := RenderingServer.canvas_item_create()
	RenderingServer.canvas_item_set_parent(item, canvas)
	RenderingServer.canvas_item_set_material(item, material)
	RenderingServer.canvas_item_add_rect(item, Rect2(0.0, 0.0, 2.0, 2.0), Color.WHITE)
	# The first pictures may come out empty, while the shader compiles.
	for i in 3:
		await RenderingServer.frame_post_draw
	var picture := RenderingServer.texture_2d_get(RenderingServer.viewport_get_texture(viewport))
	if picture != null and not picture.is_empty():
		var pixel := picture.get_pixel(0, 0)
		var read := ((pixel.r8 * 256.0 + pixel.g8) * 256.0 + pixel.b8 + 0.5) / 16777216.0 * rollover
		if time >= 0.0 and absf(read - time) > 0.001:
			missed = wrapf(read - time, -rollover * 0.5, rollover * 0.5)
		time = read
	for rid: RID in [item, canvas, viewport, material, shader]:
		RenderingServer.free_rid(rid)
	_is_reading = false
