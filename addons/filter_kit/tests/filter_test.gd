extends RefCounted

## Base of every FilterKit test file: `check(cond, what)` records one result. The runner calls each `test_*` method.
## The builders make what a game has: a ScreenFilter in the tree.

const STYLES := "res://addons/filter_kit/styles/"
const NES := preload("res://addons/filter_kit/styles/nes.tres")
const GAME_BOY := preload("res://addons/filter_kit/styles/game_boy.tres")
const WARM := preload("res://addons/filter_kit/styles/warm.tres")

var fails: int = 0
var passes: int = 0
var tree: SceneTree


func check(ok: bool, what: String) -> void:
	if ok:
		passes += 1
	else:
		fails += 1
		print("  FAIL %s" % what)


## A ScreenFilter under a fresh Node, in the tree. `setup(filter)` runs before it enters the tree.
func filter_in_tree(setup := Callable()) -> ScreenFilter:
	var holder := Node.new()
	holder.name = "Holder"
	var filter := ScreenFilter.new()
	filter.name = "ScreenFilter"
	holder.add_child(filter)
	if setup.is_valid():
		setup.call(filter)
	tree.root.add_child(holder)
	return filter


## Frees the filter's holder (what filter_in_tree() added).
func drop(filter: ScreenFilter) -> void:
	var holder := filter.get_parent()
	holder.get_parent().remove_child(holder)
	holder.free()


## The filter's own canvas layer and rectangle (internal children).
func layer_of(filter: ScreenFilter) -> CanvasLayer:
	return filter.get_child(0, true) as CanvasLayer


func rect_of(filter: ScreenFilter) -> ColorRect:
	return layer_of(filter).get_child(0) as ColorRect


## A style with only `values` changed from the defaults.
func style_with(values: Dictionary) -> FilterStyle:
	var style := FilterStyle.new()
	for key: String in values:
		style.set(key, values[key])
	return style


func frames(count: int) -> void:
	for i in count:
		await tree.process_frame


## How many whorls flow out of the filter's warps in a frame of `delta` game seconds.
func flowed(filter: ScreenFilter, delta: float) -> float:
	filter._warp_time = 0.0
	filter._process(delta)
	return filter._warp_time
