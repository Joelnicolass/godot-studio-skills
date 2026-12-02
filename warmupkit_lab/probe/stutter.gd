extends Node3D

## Measures the hitch of an effect's first appearance, with a window (headless draws nothing).
## --warm=0: 30 effects with shaders never drawn before appear one per frame; --warm=1: a Warmup draws them first.
## On the web, `?warm=1` in the page's address does the same (the browser caps frames at the screen's rate).
## Prints WARMUP STUTTER with the longest and the mean frame while they appear, the idle frame, and, on Forward+ and
## Mobile, the pipelines compiled while they appeared. Each run makes new shaders (from the clock and the process),
## so Godot's shader cache on disk does not help.

const EFFECTS := 30
const IDLE_FRAMES := 30

var _effects: Array[PackedScene] = []
var _warm := false
var _phase := "idle"
var _frames := 0
var _last_usec := 0
var _idle_ms: Array[float] = []
var _spawn_ms: Array[float] = []
var _pipelines_before := 0.0
var _next := 0

@onready var _camera: Camera3D = $Camera


func _ready() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	_warm = OS.get_cmdline_user_args().has("--warm=1")
	if OS.has_feature("web"):
		_warm = str(JavaScriptBridge.eval("location.search")).contains("warm=1")
	var rng := RandomNumberGenerator.new()
	# New shaders every run: Godot keeps compiled shaders on disk, so a seed that repeats measures its cache.
	rng.seed = hash(
		"%d-%d-%d" % [int(Time.get_unix_time_from_system() * 1000.0), Time.get_ticks_usec(), OS.get_process_id()]
	)
	for i in EFFECTS:
		_effects.append(_effect(i, rng))
	if _warm:
		var warmup := Warmup.new()
		warmup.scan = false
		warmup.scenes = _effects
		warmup.screen = load("res://addons/warmup_kit/screen/warmup_screen.tscn") as PackedScene
		warmup.finished.connect(func() -> void: _phase = "settle")
		add_child(warmup)
	else:
		_phase = "settle"


func _process(_delta: float) -> void:
	var now := Time.get_ticks_usec()
	var ms := (now - _last_usec) / 1000.0
	_last_usec = now
	match _phase:
		"settle":
			_frames += 1
			if _frames > 20 and get_tree().get_nodes_in_group(WarmupScreen.GROUP).is_empty():
				_phase = "measure_idle"
				_frames = 0
		"measure_idle":
			if _frames > 0:
				_idle_ms.append(ms)
			_frames += 1
			if _frames > IDLE_FRAMES:
				_phase = "spawn"
				_frames = 0
				_pipelines_before = _pipelines()
		"spawn":
			if _frames > 0:
				_spawn_ms.append(ms)
			_frames += 1
			if _next < EFFECTS:
				var effect := _effects[_next].instantiate() as Node3D
				effect.position = Vector3((_next % 6) - 2.5, 1.2 - floorf(_next / 6.0) * 0.5, 0.0)
				add_child(effect)
				_next += 1
			elif _frames > EFFECTS + 2:
				_report()


func _report() -> void:
	_phase = "done"
	var spawn_max: float = _spawn_ms.max()
	var spawn_mean := _mean(_spawn_ms)
	var idle_mean := _mean(_idle_ms)
	var compiled := _pipelines() - _pipelines_before
	print(
		(
			"WARMUP STUTTER renderer=%s warm=%d spawn_max_ms=%.1f spawn_mean_ms=%.2f idle_mean_ms=%.2f pipelines=%d"
			% [RenderingServer.get_current_rendering_method(), int(_warm), spawn_max, spawn_mean, idle_mean, compiled]
		)
	)
	get_tree().quit()


func _effect(index: int, rng: RandomNumberGenerator) -> PackedScene:
	var shader := Shader.new()
	var a := rng.randf_range(1.0, 9.0)
	var b := rng.randf_range(0.1, 0.9)
	shader.code = (
		"shader_type spatial;\nrender_mode blend_add, cull_disabled;\n"
		+ "uniform vec4 tint : source_color = vec4(1.0, 0.5, 0.2, 1.0);\n"
		+ "void fragment() {\n"
		+ "\tfloat w = sin(UV.x * %.4f + TIME) * cos(UV.y * %.4f) + %.4f;\n" % [a, a * 1.7, b]
		+ "\tfor (int i = 0; i < %d; i++) { w = fract(w * %.4f + float(i) * %.4f); }\n" % [8 + index % 5, a, b]
		+ "\tALBEDO = tint.rgb * w;\n\tEMISSION = tint.rgb * w * %.4f;\n\tROUGHNESS = %.4f;\n}\n" % [a * 0.1, b]
	)
	var material := ShaderMaterial.new()
	material.shader = shader
	var root := Node3D.new()
	root.name = "Effect%d" % index
	var mesh := MeshInstance3D.new()
	mesh.name = "Mesh"
	var sphere := SphereMesh.new()
	sphere.radius = 0.2
	sphere.height = 0.4
	mesh.mesh = sphere
	mesh.material_override = material
	root.add_child(mesh)
	mesh.owner = root
	var scene := PackedScene.new()
	scene.pack(root)
	root.free()
	return scene


func _pipelines() -> float:
	var total := 0.0
	for monitor: Performance.Monitor in [
		Performance.PIPELINE_COMPILATIONS_CANVAS,
		Performance.PIPELINE_COMPILATIONS_MESH,
		Performance.PIPELINE_COMPILATIONS_SURFACE,
		Performance.PIPELINE_COMPILATIONS_DRAW,
		Performance.PIPELINE_COMPILATIONS_SPECIALIZATION,
	]:
		total += Performance.get_monitor(monitor)
	return total


func _mean(values: Array[float]) -> float:
	if values.is_empty():
		return 0.0
	var total := 0.0
	for value in values:
		total += value
	return total / values.size()
