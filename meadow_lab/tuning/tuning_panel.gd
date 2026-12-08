class_name TuningPanel
extends CanvasLayer

## A panel over the meadow to turn its effects on and off while it runs, with the frame time:
## Godot's SSAO and SSIL, PostKit's AO, the haze and the lens, the low mist, ways to give the clock
## more weight, and the parts that cost the most. Nothing it changes is saved. It starts hidden; P
## shows and hides it.

## The meadow (meadow.tscn) it tunes.
@export var meadow: Node3D

# The fog as it was before the haze moved to the volumetric fog.
const HAZE_BEFORE := {
	&"fog_density": 0.004, &"fog_height_density": 0.04, &"volumetric_fog_density": 0.0025,
	&"volumetric_fog_ambient_inject": 0.8, &"volumetric_fog_anisotropy": 0.5,
}
# A longer lens from a little farther: the clock takes half the picture's height.
const CLOSE_VIEW := Vector4(0.0, 4.0, 12.0, 22.0)
const QUALITIES: PackedStringArray = ["Very low", "Low", "Medium", "High", "Ultra"]
# GeometryInstance3D.GIMode, in its order.
const GI_MODES: PackedStringArray = ["Disabled", "Static", "Dynamic"]

var _env: Environment
var _stack: PostStack
var _camera: OrbitCamera
var _sun: DirectionalLight3D
var _field: GrassField3D
var _clock: Node3D
var _mist: MistField3D
var _clear: GrassClear3D
var _clock_body: BaseMaterial3D
var _pool: SpotLight3D
var _pool_energy := 0.0
var _haze_now := {}
var _candles_casting: Array[bool] = []
# They start as project.godot sets them.
var _ssao_quality := ProjectSettings.get_setting("rendering/environment/ssao/quality", 2) as RenderingServer.EnvironmentSSAOQuality
var _ssao_half := ProjectSettings.get_setting("rendering/environment/ssao/half_size", true) as bool
var _ssil_quality := ProjectSettings.get_setting("rendering/environment/ssil/quality", 2) as RenderingServer.EnvironmentSSILQuality
var _ssil_half := ProjectSettings.get_setting("rendering/environment/ssil/half_size", true) as bool
var _panel: PanelContainer
var _fps: Label
var _frames := 0
var _elapsed := 0.0


func _ready() -> void:
	# A child of the meadow is ready before the meadow itself.
	if not meadow.is_node_ready():
		await meadow.ready
	_env = (meadow.get_node("WorldEnvironment") as WorldEnvironment).environment
	_stack = meadow.get_node("PostStack") as PostStack
	_camera = meadow.get_node("%Camera") as OrbitCamera
	_sun = meadow.get_node("Sun") as DirectionalLight3D
	_field = meadow.get_node("%GrassField3D") as GrassField3D
	_clock = meadow.get_node("%GrandfatherClock") as Node3D
	_mist = meadow.get_node("%MistField3D") as MistField3D
	_clear = _clock.get_node("GrassClear3D") as GrassClear3D
	_clock_body = load("res://clock/materials/clock_body.tres") as BaseMaterial3D
	for key in HAZE_BEFORE:
		_haze_now[key] = _env.get(key)
	for holder in meadow.get_node("Candles").get_children():
		_candles_casting.append(holder.get_meta(&"casts", holder.shadows))
	_pool = SpotLight3D.new()
	_pool.name = "SunPool"
	_pool.spot_range = 70.0
	_pool.spot_angle = 6.0
	_pool.shadow_enabled = true
	_pool.light_volumetric_fog_energy = 1.0
	_pool.visible = false
	meadow.add_child(_pool)
	_apply_ssao()
	_apply_ssil()
	_build()


func _process(delta: float) -> void:
	_frames += 1
	_elapsed += delta
	if _elapsed >= 0.5:
		_fps.text = "%.0f fps   %.1f ms" % [_frames / _elapsed, _elapsed * 1000.0 / _frames]
		_frames = 0
		_elapsed = 0.0
	# The sun through a gap in the clouds: a narrow beam from the sun's side onto the clearing.
	var toward := _sun.global_basis.z.normalized()
	_pool.visible = _pool_energy > 0.0 and toward.y > 0.05
	if _pool.visible:
		var target := _clock.global_position + Vector3(0.0, 1.0, 0.0)
		_pool.global_position = target + toward * 50.0
		_pool.look_at(target)
		_pool.light_color = _sun.light_color
		_pool.light_energy = _pool_energy * _sun.light_energy


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key != null and key.pressed and not key.echo and key.keycode == KEY_P:
		_panel.visible = not _panel.visible
		get_viewport().set_input_as_handled()


func _build() -> void:
	_panel = PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.0, 0.0, 0.0, 0.6)
	style.set_content_margin_all(10.0)
	_panel.add_theme_stylebox_override(&"panel", style)
	_panel.set_anchors_and_offsets_preset(Control.PRESET_RIGHT_WIDE)
	_panel.offset_left = -380.0
	_panel.visible = false
	add_child(_panel)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_panel.add_child(scroll)
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(box)
	_fps = Label.new()
	_fps.add_theme_font_size_override(&"font_size", 22)
	box.add_child(_fps)
	_note(box, "P hides this panel. Nothing here is saved.")

	_section(box, "Frame")
	_check(box, "V-Sync (off: the real frame time)", DisplayServer.window_get_vsync_mode() != DisplayServer.VSYNC_DISABLED,
		func(on: bool) -> void: DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if on else DisplayServer.VSYNC_DISABLED))
	_slider(box, "Resolution (FSR 2)", 0.5, 1.0, 0.01, get_viewport().scaling_3d_scale,
		func(v: float) -> void: get_viewport().scaling_3d_scale = v)

	_section(box, "Godot SSAO (needs the depth prepass, off in project.godot)")
	_check(box, "On", _env.ssao_enabled, func(on: bool) -> void: _env.ssao_enabled = on)
	_options(box, "Quality", QUALITIES, _ssao_quality, func(i: int) -> void:
		_ssao_quality = i as RenderingServer.EnvironmentSSAOQuality
		_apply_ssao())
	_check(box, "Half size", _ssao_half, func(on: bool) -> void:
		_ssao_half = on
		_apply_ssao())
	_slider(box, "Intensity", 0.0, 4.0, 0.05, 2.0, func(v: float) -> void: _env.ssao_intensity = v)
	_slider(box, "Radius (m)", 0.2, 3.0, 0.05, 1.0, func(v: float) -> void: _env.ssao_radius = v)
	_env.ssao_intensity = 2.0
	_env.ssao_radius = 1.0
	_env.ssao_light_affect = 0.0

	_section(box, "Godot SDFGI (global light)")
	_check(box, "On", _env.sdfgi_enabled, func(on: bool) -> void: _env.sdfgi_enabled = on)
	_slider(box, "Energy", 0.0, 3.0, 0.05, _env.sdfgi_energy, func(v: float) -> void: _env.sdfgi_energy = v)
	_slider(box, "Bounces", 0.0, 1.0, 0.05, _env.sdfgi_bounce_feedback, func(v: float) -> void: _env.sdfgi_bounce_feedback = v)
	var lab_parts: Array = meadow.get_node("Woods").get_children() + meadow.get_node("Candles").get_children()
	_check(box, "Trees and candles in it", lab_parts.any(func(n: Node) -> bool: return n.gi_mode == GeometryInstance3D.GI_MODE_STATIC), func(on: bool) -> void:
		for node in lab_parts:
			node.gi_mode = GeometryInstance3D.GI_MODE_STATIC if on else GeometryInstance3D.GI_MODE_DISABLED
		_rebuild_sdfgi())
	_check(box, "Grass in it", _field.quality.gi_mode == GeometryInstance3D.GI_MODE_STATIC, func(on: bool) -> void:
		_field.quality.gi_mode = GeometryInstance3D.GI_MODE_STATIC if on else GeometryInstance3D.GI_MODE_DISABLED
		_rebuild_sdfgi())
	_options(box, "Mist", GI_MODES, _mist.gi_mode, func(i: int) -> void:
		_mist.gi_mode = i as GeometryInstance3D.GIMode
		_rebuild_sdfgi())

	_section(box, "Godot SSR (reflections)")
	_check(box, "On", _env.ssr_enabled, func(on: bool) -> void: _env.ssr_enabled = on)
	_slider(box, "Steps", 16.0, 256.0, 8.0, _env.ssr_max_steps, func(v: float) -> void: _env.ssr_max_steps = int(v))

	_section(box, "Godot SSIL (bounced light)")
	_check(box, "On", _env.ssil_enabled, func(on: bool) -> void: _env.ssil_enabled = on)
	_options(box, "Quality", QUALITIES, _ssil_quality, func(i: int) -> void:
		_ssil_quality = i as RenderingServer.EnvironmentSSILQuality
		_apply_ssil())
	_check(box, "Half size", _ssil_half, func(on: bool) -> void:
		_ssil_half = on
		_apply_ssil())
	_slider(box, "Intensity", 0.0, 2.0, 0.05, _env.ssil_intensity, func(v: float) -> void: _env.ssil_intensity = v)
	_slider(box, "Radius (m)", 1.0, 16.0, 0.5, _env.ssil_radius, func(v: float) -> void: _env.ssil_radius = v)

	_section(box, "PostKit AO (from depth only)")
	_check(box, "On", _stack.is_on(PostStack.Effect.AO), func(on: bool) -> void: _stack.set_effect(PostStack.Effect.AO, on))
	_slider(box, "Intensity", 0.0, 4.0, 0.05, _param(&"ao_intensity"), func(v: float) -> void: _set_param(&"ao_intensity", v))
	_slider(box, "Radius (m)", 0.05, 3.0, 0.05, _param(&"ao_radius_m"), func(v: float) -> void: _set_param(&"ao_radius_m", v))

	_section(box, "Air and lens")
	_check(box, "Volumetric haze (off: the plain fog as before)", true, _set_haze)
	_slider(box, "God rays", 0.0, 2.0, 0.05, _param(&"rays_strength"), func(v: float) -> void: _set_param(&"rays_strength", v))
	_slider(box, "Vignette", 0.0, 1.0, 0.01, _param(&"vignette_strength"), func(v: float) -> void: _set_param(&"vignette_strength", v))
	_slider(box, "Colour fringes (px)", 0.0, 4.0, 0.1, _param(&"fringe_px"), func(v: float) -> void: _set_param(&"fringe_px", v))
	_slider(box, "Cloud shadows", 0.0, 1.0, 0.05, meadow.get_node("SkyCloudShadows").get(&"darkness"),
		func(v: float) -> void: meadow.get_node("SkyCloudShadows").set(&"darkness", v))

	_section(box, "Low mist (MistKit)")
	_check(box, "On", _mist.visible, func(on: bool) -> void: _mist.visible = on)
	_slider(box, "Top (m)", 0.3, 3.0, 0.05, _mist.height, func(v: float) -> void: _mist.height = v)
	_slider(box, "Density", 0.05, 2.0, 0.05, _mist.density, func(v: float) -> void: _mist.density = v)
	_color(box, "Colour", _mist.color, func(c: Color) -> void: _mist.color = c)
	_slider(box, "Banks (1: everywhere)", 0.0, 1.0, 0.05, _mist.coverage, func(v: float) -> void: _mist.coverage = v)
	_slider(box, "Bank size (m)", 2.0, 60.0, 1.0, _mist.bank_size, func(v: float) -> void: _mist.bank_size = v)
	_slider(box, "Wisps", 0.0, 1.0, 0.05, _mist.breakup, func(v: float) -> void: _mist.breakup = v)
	_slider(box, "Its own wind (m/s)", 0.0, 1.0, 0.01, _mist.wind.length(), func(v: float) -> void: _mist.wind = Vector2(0.05, 0.14).normalized() * v)
	_slider(box, "Banks change shape (m/s)", 0.0, 1.0, 0.01, _mist.evolve, func(v: float) -> void: _mist.evolve = v)
	_slider(box, "Goes round the clock and candles", 0.0, 1.0, 0.05, 1.0, _set_mist_parting)
	_slider(box, "Steps (cost)", 2.0, 32.0, 1.0, _mist.steps, func(v: float) -> void: _mist.steps = int(v))

	_section(box, "The clock")
	_slider(box, "Wood roughness", 0.2, 1.0, 0.05, _clock_body.roughness, func(v: float) -> void: _clock_body.roughness = v)
	_check(box, "Close framing (12 m, 22° lens)", false, func(on: bool) -> void:
		var view: Vector4 = CLOSE_VIEW if on else (meadow.get(&"views") as Array)[0]
		_camera.set_view(view.x, view.y, view.z, view.w))
	_slider(box, "Clearing (m)", 0.4, 4.0, 0.1, _clear.radius, func(v: float) -> void: _clear.radius = v)
	_slider(box, "Sun through a gap", 0.0, 3.0, 0.05, 0.0, func(v: float) -> void: _pool_energy = v)

	_section(box, "What costs (off to see how much)")
	_check(box, "Grass", true, func(on: bool) -> void:
		_field.visible = on
		(meadow.get_node("%NearBlades") as Node3D).visible = on)
	_options(box, "Grass segments", PackedStringArray(["1", "2", "4", "8"]), [1, 2, 4, 8].find(_field.quality.segments),
		func(i: int) -> void: _field.quality.segments = [1, 2, 4, 8][i])
	_slider(box, "Grass reach (m)", 20.0, 50.0, 1.0, _field.quality.radius, func(v: float) -> void: _field.quality.radius = v)
	_check(box, "Woods", true, func(on: bool) -> void: (meadow.get_node("Woods") as Node3D).visible = on)
	_check(box, "Sun's shadow", _sun.shadow_enabled, func(on: bool) -> void: _sun.shadow_enabled = on)
	_check(box, "Candles' shadows", meadow.get_node("Candles").get_children().any(func(h: Node) -> bool: return h.shadows), func(on: bool) -> void:
		var holders := meadow.get_node("Candles").get_children()
		for i in holders.size():
			holders[i].shadows = on and _candles_casting[i])


func _apply_ssao() -> void:
	RenderingServer.environment_set_ssao_quality(_ssao_quality, _ssao_half, _setting("ssao/adaptive_target", 0.5),
		_setting("ssao/blur_passes", 2), _setting("ssao/fadeout_from", 50.0), _setting("ssao/fadeout_to", 300.0))


func _apply_ssil() -> void:
	RenderingServer.environment_set_ssil_quality(_ssil_quality, _ssil_half, _setting("ssil/adaptive_target", 0.5),
		_setting("ssil/blur_passes", 4), _setting("ssil/fadeout_from", 50.0), _setting("ssil/fadeout_to", 300.0))


# A rendering/environment setting of project.godot, or its default.
func _setting(name: String, default: Variant) -> Variant:
	return ProjectSettings.get_setting("rendering/environment/" + name, default)


func _set_haze(volumetric: bool) -> void:
	for key in HAZE_BEFORE:
		_env.set(key, _haze_now[key] if volumetric else HAZE_BEFORE[key])


# Every stirrer in the meadow: the clock's and the candleholders'.
func _set_mist_parting(strength: float) -> void:
	for node in get_tree().get_nodes_in_group(MistStirrer3D.GROUP):
		(node as MistStirrer3D).strength = strength


# The post pass draws a copy of its look: change the copy.
func _param(name: StringName) -> float:
	var value: Variant = _stack.material().get_shader_parameter(name)
	if value == null:
		value = RenderingServer.shader_get_parameter_default(_stack.material().shader.get_rid(), name)
	return float(value) if value != null else 0.0


func _set_param(name: StringName, value: float) -> void:
	# Both of the stack's passes (the shade pass has the AO and contact shadows).
	_stack.set_look_value(name, value)


# SDFGI builds its cells again, with what now takes part in it.
func _rebuild_sdfgi() -> void:
	if not _env.sdfgi_enabled:
		return
	_env.sdfgi_enabled = false
	await get_tree().process_frame
	_env.sdfgi_enabled = true


func _section(box: VBoxContainer, text: String) -> void:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override(&"font_size", 17)
	label.add_theme_color_override(&"font_color", Color(1.0, 0.85, 0.55))
	box.add_child(HSeparator.new())
	box.add_child(label)


func _note(box: VBoxContainer, text: String) -> void:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override(&"font_size", 13)
	label.modulate = Color(1.0, 1.0, 1.0, 0.7)
	box.add_child(label)


func _check(box: VBoxContainer, text: String, on: bool, apply: Callable) -> void:
	var check := CheckBox.new()
	check.text = text
	check.button_pressed = on
	check.focus_mode = Control.FOCUS_NONE
	check.toggled.connect(apply)
	box.add_child(check)


func _color(box: VBoxContainer, text: String, value: Color, apply: Callable) -> void:
	var row := HBoxContainer.new()
	var label := Label.new()
	label.text = text
	label.custom_minimum_size.x = 150.0
	var picker := ColorPickerButton.new()
	picker.color = value
	picker.edit_alpha = false
	picker.custom_minimum_size = Vector2(60.0, 24.0)
	picker.focus_mode = Control.FOCUS_NONE
	picker.color_changed.connect(apply)
	row.add_child(label)
	row.add_child(picker)
	box.add_child(row)


func _slider(box: VBoxContainer, text: String, low: float, high: float, step: float, value: float, apply: Callable) -> void:
	var row := HBoxContainer.new()
	var label := Label.new()
	label.text = text
	label.custom_minimum_size.x = 150.0
	var slider := HSlider.new()
	slider.min_value = low
	slider.max_value = high
	slider.step = step
	slider.value = value
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.focus_mode = Control.FOCUS_NONE
	var shown := Label.new()
	shown.custom_minimum_size.x = 46.0
	shown.text = "%.2f" % value
	slider.value_changed.connect(func(v: float) -> void:
		shown.text = "%.2f" % v
		apply.call(v))
	row.add_child(label)
	row.add_child(slider)
	row.add_child(shown)
	box.add_child(row)


func _options(box: VBoxContainer, text: String, items: PackedStringArray, index: int, apply: Callable) -> void:
	var row := HBoxContainer.new()
	var label := Label.new()
	label.text = text
	label.custom_minimum_size.x = 150.0
	var options := OptionButton.new()
	for item in items:
		options.add_item(item)
	options.selected = index
	options.focus_mode = Control.FOCUS_NONE
	options.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	options.item_selected.connect(apply)
	row.add_child(label)
	row.add_child(options)
	box.add_child(row)
