extends RefCounted

## Base of every StrokeKit test file: `check(cond, what)` records one result. The runner calls each `test_*` method.
## The builders make what a game has: a stroke in the tree, with a style and a line.

const STYLES := "res://addons/stroke_kit/styles/"
const STEP := 1.0 / 60.0

var fails: int = 0
var passes: int = 0
var tree: SceneTree


func check(ok: bool, what: String) -> void:
	if ok:
		passes += 1
	else:
		fails += 1
		print("  FAIL %s" % what)


func near(a: float, b: float, by := 0.0001) -> bool:
	return absf(a - b) <= by


func gradient(color: Color) -> Gradient:
	var out := Gradient.new()
	out.offsets = PackedFloat32Array([0.0, 1.0])
	out.colors = PackedColorArray([color, color])
	return out


## A style with a red inside, a whole beat of 0.6 s and `values` over that.
func style_with(values := {}) -> StrokeStyle:
	var style := StrokeStyle.new()
	style.fill = gradient(Color.RED)
	style.arrive_time = 0.1
	style.stick_time = 0.1
	style.follow_time = 0.1
	style.stay_time = 0.1
	style.close_time = 0.2
	style.hit_at = 0.5
	for key: String in values:
		style.set(key, values[key])
	return style


## A Stroke3D in the tree with a straight line of 2 m, from -1 to 1. `setup(stroke)` runs before it enters.
func stroke_in_tree(setup := Callable()) -> Stroke3D:
	var stroke := Stroke3D.new()
	stroke.style = style_with()
	stroke.curve = StrokeShapes.arc(2.0, 0.0)
	if setup.is_valid():
		setup.call(stroke)
	see()
	tree.root.add_child(stroke)
	return stroke


## A camera at 3 m, once for the whole run: with none, nothing is seen and nothing is drawn.
func see() -> Camera3D:
	var camera := tree.root.get_node_or_null(^"Eye") as Camera3D
	if camera == null:
		camera = Camera3D.new()
		camera.name = "Eye"
		camera.position.z = 3.0
		tree.root.add_child(camera)
	return camera


func stroke_2d_in_tree(setup := Callable()) -> Stroke2D:
	var stroke := Stroke2D.new()
	stroke.style = style_with()
	stroke.curve = StrokeShapes.flat(StrokeShapes.arc(1.0, 0.0))
	if setup.is_valid():
		setup.call(stroke)
	tree.root.add_child(stroke)
	return stroke


## What it is drawn with.
func shown_by(stroke: Node, key: StringName) -> Variant:
	var paint: Object = stroke.get(&"_paint") if stroke is Stroke2D else (stroke.get(&"_paints") as Array)[0]
	return (paint.get(&"material") as ShaderMaterial).get_shader_parameter(key)


func frames(count: int) -> void:
	for i in count:
		await tree.process_frame


## Moves a beat on by `seconds` in frames of 1/60 s.
func run_for(run: StrokeRun, seconds: float) -> void:
	for i in roundi(seconds / STEP):
		run.step(STEP)
