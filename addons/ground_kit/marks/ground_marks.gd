class_name GroundMarks
extends SubViewport

## The marks of a `SoftGround3D`, which creates and drives this node: it remembers every one of them and draws the ones
## around the camera on a map, only when a mark is added or coming up, or the camera moved on.

const SHADER := preload("res://addons/ground_kit/marks/ground_mark.gdshader")

# Marks are kept by squares of this side, to find quickly the ones around the camera.
const _SQUARE_M := 8.0
# The mipmap of a shape that crumbled all it can.
const _CRUMBLED_LOD := 5.0


## A mark on the ground.
class Print:
	var mark: GroundMark
	var at: Vector2
	var turn: float
	var is_mirrored: bool
	## In meters.
	var depth: float
	var rim: float
	## 0 keeps every detail of the shape and 1 almost none.
	var crumbled: float
	## When it was added, in seconds of these marks.
	var born: float


## The oldest marks go once there are more than these.
var max_marks := 8192
## The side of the square of ground that the map covers.
var area_m := 24.0
## How long a mark takes to come up. 0 is at once.
var appear_s := 0.0
## The center of that square.
var center := Vector2.INF

var _squares: Dictionary[Vector2i, Array] = {}
var _by_age: Array[Print] = []
var _brushes: Dictionary[GroundMark, MultiMeshInstance2D] = {}
var _is_stale := true
var _now := 0.0
var _placed_at := 0.0
# The map is up to date until then, and the last mark is whole by then.
var _drawn_at := 0.0
var _whole_at := 0.0


func _init(pixels := 2048) -> void:
	size = Vector2i(pixels, pixels)
	use_hdr_2d = true
	disable_3d = true
	transparent_bg = true
	render_target_update_mode = SubViewport.UPDATE_DISABLED


## Leaves `added` on the map.
func add(added: Print) -> void:
	var at := added.at
	added.born = _now
	_squares.get_or_add(_square_of(at), []).append(added)
	_by_age.append(added)
	while _by_age.size() > max_marks:
		var oldest: Print = _by_age.pop_front()
		_squares[_square_of(oldest.at)].erase(oldest)
	if center.is_finite() and Rect2(center, Vector2.ZERO).grow(area_m).has_point(at):
		_is_stale = true


func clear() -> void:
	_squares.clear()
	_by_age.clear()
	_is_stale = true


## Keeps the marks of `other`, which is about to go.
func take_from(other: GroundMarks) -> void:
	_squares = other._squares
	_by_age = other._by_age
	_now = other._now
	_is_stale = true


func count() -> int:
	return _by_age.size()


## Every mark that can be on a map around `around`, from the oldest square to the newest.
func near(around: Vector2) -> Array[Print]:
	var found: Array[Print] = []
	var first := _square_of(around - Vector2.ONE * (area_m * 0.5 + 1.0))
	var last := _square_of(around + Vector2.ONE * (area_m * 0.5 + 1.0))
	for y in range(first.y, last.y + 1):
		for x in range(first.x, last.x + 1):
			found.append_array(_squares.get(Vector2i(x, y), []))
	return found


## Moves the map to `new_center` and draws it if something changed. `delta` is the time since the last call.
func refresh(new_center: Vector2, delta := 0.0) -> void:
	_now += delta
	if _is_stale or new_center != center:
		center = new_center
		_is_stale = false
		_place()
	elif _drawn_at >= _whole_at:
		return
	_drawn_at = _now
	for mark in _brushes:
		var paint: ShaderMaterial = _brushes[mark].material
		paint.set_shader_parameter(&"area", Vector3(center.x, center.y, area_m))
		paint.set_shader_parameter(&"appear_s", appear_s)
		paint.set_shader_parameter(&"since_s", _now - _placed_at)
	render_target_update_mode = SubViewport.UPDATE_ONCE


## Whether some mark on the map is still coming up.
func is_appearing() -> bool:
	return _drawn_at < _whole_at


func _place() -> void:
	_placed_at = _now
	_whole_at = 0.0
	var by_mark: Dictionary[GroundMark, Array] = {}
	for each in near(center):
		by_mark.get_or_add(each.mark, []).append(each)
	for mark in _brushes:
		_brushes[mark].visible = mark in by_mark
	for mark in by_mark:
		_place_marks(_brush_of(mark), by_mark[mark])


func _place_marks(brush: MultiMeshInstance2D, prints: Array) -> void:
	var pixels_per_meter := size.x / area_m
	var copies := brush.multimesh
	if copies.instance_count < prints.size():
		copies.instance_count = nearest_po2(prints.size())
	copies.visible_instance_count = prints.size()
	for i in prints.size():
		var each: Print = prints[i]
		var side := -1.0 if each.is_mirrored else 1.0
		# The y of a quad goes up and the one of the canvas down: turned over, the front of the mark goes ahead.
		var scaled := each.mark.size_m * pixels_per_meter * Vector2(side, -1.0)
		var place := Transform2D(each.turn, Vector2.ZERO).scaled_local(scaled)
		place.origin = (each.at - center) * pixels_per_meter + Vector2(size) * 0.5
		copies.set_instance_transform_2d(i, place)
		var age := minf(_now - each.born, appear_s)
		copies.set_instance_custom_data(i, Color(each.depth, each.rim, each.crumbled * _CRUMBLED_LOD, age))
		_whole_at = maxf(_whole_at, each.born + appear_s)


func _brush_of(mark: GroundMark) -> MultiMeshInstance2D:
	if mark in _brushes:
		return _brushes[mark]
	var paint := ShaderMaterial.new()
	paint.shader = SHADER
	paint.set_shader_parameter(&"shape", mark.shape)
	var copies := MultiMesh.new()
	copies.use_custom_data = true
	copies.mesh = QuadMesh.new()
	var brush := MultiMeshInstance2D.new()
	brush.multimesh = copies
	brush.material = paint
	add_child(brush)
	_brushes[mark] = brush
	return brush


static func _square_of(at: Vector2) -> Vector2i:
	return Vector2i((at / _SQUARE_M).floor())
