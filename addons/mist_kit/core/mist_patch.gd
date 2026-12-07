# gdlint: disable=max-public-methods
@tool
class_name MistPatch
extends RefCounted
## The mist's window as data, with nothing drawn: where it is, how big, the ground under it, the
## effects playing on it and the pushes waiting for the next step of the simulation. A MistField3D
## keeps one ([member MistField3D.patch]) and hands what it holds to the GPU; a test reads it with no
## display.
##
## Everything is in the field's own space: x and z across, y up from the field. The window covers
## [member size] around [member center]; it moves in whole ground cells ([method move_to]), so the
## mist and the ground stay where they are in the world while the window follows the player.

## Pushes one step takes at most: past it, the oldest are dropped (a push is for one step only).
const MAX_PUSHES := 16
## Played effects that can go at once, and pushes that can wait at most: past it, the oldest go.
const MAX_WAITING := 64
## The fastest the mist moves, in metres a second (what the simulation can hold).
const MAX_SPEED := 8.0

## The window's width (x) and depth (z), in metres. Read it; a MistField3D sets it from its own
## [member MistField3D.size] (setting it here leaves the field's simulation and draw behind).
var size := Vector2(24.0, 24.0):
	set(value):
		size = Vector2(maxf(value.x, 0.5), maxf(value.y, 0.5))
## The window's middle, in the field's space (x, z). [method move_to] moves it.
var center := Vector2.ZERO
## How many ground heights it keeps across x and z (one per cell, at the cell's middle). Setting it
## lays the ground flat. A MistField3D sets it from its [member MistField3D.resolution].
var ground_cells := Vector2i(64, 64):
	set(value):
		ground_cells = Vector2i(clampi(value.x, 2, 1024), clampi(value.y, 2, 1024))
		flat()

var _heights := PackedFloat32Array()
var _unread := PackedByteArray()
var _unread_count := 0
# Where the next look for unread cells starts (the cells before it were read).
var _scan_from := 0
# The lowest and the highest height: kept as heights are set, worked out again on a move.
var _low := 0.0
var _high := 0.0
var _pushes: Array[Array] = []
var _plays: Array[Dictionary] = []
# The simulation's time since its last step, for [method due].
var _since := 0.0


func _init() -> void:
	flat()


## Where `local` (the field's space) is in the window: 0 to 1 across x and z.
func uv_of(local: Vector3) -> Vector2:
	return (Vector2(local.x, local.z) - center) / size + Vector2(0.5, 0.5)


## The field's space at `uv` of the window, on the field's plane (y 0).
func local_of(uv: Vector2) -> Vector3:
	var at := (uv - Vector2(0.5, 0.5)) * size + center
	return Vector3(at.x, 0.0, at.y)


## True when `local` is over the window.
func covers(local: Vector3) -> bool:
	var uv := uv_of(local)
	return uv.x >= 0.0 and uv.y >= 0.0 and uv.x <= 1.0 and uv.y <= 1.0


## How wide a ground cell is, in metres (x, z). The window moves in whole cells.
func cell_size() -> Vector2:
	return size / Vector2(ground_cells)


## Moves the window's middle toward `to` (the field's space, x and z), in whole cells. The heights it
## already had stay where they are in the world; the cells that came in take their nearest
## neighbour's height until they are read ([method unread]). Returns how many cells it moved.
func move_to(to: Vector2) -> Vector2i:
	var cell := cell_size()
	var moved := Vector2i(roundi((to.x - center.x) / cell.x), roundi((to.y - center.y) / cell.y))
	if moved == Vector2i.ZERO:
		return moved
	center += Vector2(moved) * cell
	var width := ground_cells.x
	var depth := ground_cells.y
	var old := _heights
	var old_unread := _unread
	_heights = PackedFloat32Array()
	_unread = PackedByteArray()
	for z in depth:
		var from_z := z + moved.y
		var row_z := clampi(from_z, 0, depth - 1)
		var row := old.slice(row_z * width, row_z * width + width)
		var row_unread := old_unread.slice(row_z * width, row_z * width + width)
		if from_z != row_z:
			row_unread.fill(1)
		_heights.append_array(_shifted_heights(row, moved.x))
		_unread.append_array(_shifted_unread(row_unread, moved.x))
	_unread_count = _unread.count(1)
	_scan_from = 0
	_find_range()
	# The pushes waiting are where they were in the world: in the moved window's uv.
	var by := Vector2(moved) / Vector2(ground_cells)
	for push in _pushes:
		var at: Vector4 = push[0]
		push[0] = Vector4(at.x - by.x, at.y - by.y, at.z, at.w)
	return moved


# A row of heights read `by` cells further along: the cells past its end take its last one.
static func _shifted_heights(row: PackedFloat32Array, by: int) -> PackedFloat32Array:
	var width := row.size()
	if by == 0:
		return row
	var edge := row[width - 1] if by > 0 else row[0]
	var keep := row.slice(by) if by > 0 else row.slice(0, maxi(width + by, 0))
	var pad := PackedFloat32Array()
	pad.resize(mini(absi(by), width))
	pad.fill(edge)
	if by > 0:
		keep.append_array(pad)
		return keep
	pad.append_array(keep)
	return pad


# A row of read marks read `by` cells further along: the cells that came in are unread.
static func _shifted_unread(row: PackedByteArray, by: int) -> PackedByteArray:
	var width := row.size()
	if by == 0:
		return row
	var keep := row.slice(by) if by > 0 else row.slice(0, maxi(width + by, 0))
	var pad := PackedByteArray()
	pad.resize(mini(absi(by), width))
	pad.fill(1)
	if by > 0:
		keep.append_array(pad)
		return keep
	pad.append_array(keep)
	return pad


## The ground cells that still need reading after a move, up to `limit` of them (indices: z * cells.x
## + x).
func unread(limit := 1 << 30) -> PackedInt32Array:
	var out := PackedInt32Array()
	if _unread_count == 0:
		return out
	var count := _unread.size()
	for step in count:
		var index := (_scan_from + step) % count
		if _unread[index] != 0:
			out.append(index)
			if out.size() >= limit:
				break
	if not out.is_empty():
		_scan_from = out[0]
	return out


## How many ground cells still need reading.
func unread_count() -> int:
	return _unread_count


## Sets the ground's height in cell `index` (z * cells.x + x), metres from the field, and marks it
## read. NAN (no ground found there) keeps the height it has.
func set_height(index: int, height: float) -> void:
	if not is_nan(height):
		_heights[index] = height
		_low = minf(_low, height)
		_high = maxf(_high, height)
	if _unread[index] != 0:
		_unread[index] = 0
		_unread_count -= 1


## Applies `effect` at `local` for one step, moving with `velocity` (metres a second, the field's
## space), at `strength` 0 to 1. `seconds` is the time this call stands for: something that calls it
## every frame passes the frame's seconds, and a step that holds several frames' calls weighs each by
## its share (0: a whole step). Off the window it does nothing.
func stir(effect: MistPush, local: Vector3, velocity := Vector3.ZERO, strength := 1.0, seconds := 0.0) -> void:
	if effect == null or strength <= 0.0 or not covers(local):
		return
	if _pushes.size() >= MAX_WAITING:
		_pushes.pop_front()
	var moving := Vector2(velocity.x, velocity.z).limit_length(MAX_SPEED)
	# The packed effect, then the seconds the call stands for.
	var push: Array = []
	push.append_array(effect.packed(uv_of(local), moving, clampf(strength, 0.0, 1.0)))
	push.append(seconds)
	_pushes.append(push)


## Plays `effect` once at `local` for `seconds` (less than 0: its [member MistPush.seconds]), fading
## out; it travels with `velocity` meanwhile (metres a second, the field's space). [method advance]
## applies it each step.
func play(effect: MistPush, local: Vector3, velocity := Vector3.ZERO, strength := 1.0, seconds := -1.0) -> void:
	if effect == null or strength <= 0.0:
		return
	if _plays.size() >= MAX_WAITING:
		_plays.pop_front()
	var lasts := effect.seconds if seconds < 0.0 else seconds
	_plays.append(
		{"effect": effect, "at": local, "velocity": velocity, "strength": strength, "lasts": lasts, "left": lasts}
	)


## How many played effects are still going.
func playing() -> int:
	return _plays.size()


## Moves the played effects on by `seconds` and queues this step's push of each, fading out as it
## ends. A MistField3D calls it once a step.
func advance(seconds: float) -> void:
	var going: Array[Dictionary] = []
	for played in _plays:
		var lasts: float = played["lasts"]
		var left: float = played["left"]
		var fade := 1.0 if lasts <= 0.0 else clampf(left / lasts, 0.0, 1.0)
		var at: Vector3 = played["at"]
		var velocity: Vector3 = played["velocity"]
		stir(played["effect"] as MistPush, at, velocity, float(played["strength"]) * fade)
		played["at"] = at + velocity * seconds
		played["left"] = left - seconds
		if left - seconds > 0.0:
			going.append(played)
	_plays = going


## The seconds of the simulation's next step when one is due after `delta` more seconds, at `hz`
## steps a second; 0 when it is not due yet. A frame that lands a little early still steps (the
## frames of a 60 Hz screen are not all 1/60 s long). The step's seconds are all the time since the
## last one, at most 0.1.
func due(delta: float, hz: float) -> float:
	_since += delta
	if _since + delta * 0.5 < 1.0 / maxf(hz, 1.0):
		return 0.0
	var seconds := minf(_since, 0.1)
	_since = 0.0
	return seconds


## How many pushes wait for the next step.
func waiting() -> int:
	return _pushes.size()


## Takes the waiting pushes for a step of `step_seconds`, packed for the simulation as four arrays
## (see [method MistPush.packed]): where, motion, change, trail. Each push's strength is weighed by the
## share of the step its call stood for (see [method stir]). At most MAX_PUSHES, the newest: the older
## ones are dropped, since a push stands for one step only.
func take_pushes(step_seconds := 0.0) -> Array[PackedVector4Array]:
	var out: Array[PackedVector4Array] = []
	for kind in 4:
		out.append(PackedVector4Array())
	for i in range(maxi(_pushes.size() - MAX_PUSHES, 0), _pushes.size()):
		var push: Array = _pushes[i]
		var at: Vector4 = push[0]
		var seconds: float = push[4]
		if seconds > 0.0 and step_seconds > 0.0:
			at.w *= minf(seconds / step_seconds, 1.0)
		out[0].append(at)
		for part in range(1, 4):
			out[part].append(push[part] as Vector4)
	_pushes.clear()
	return out


## Drops the waiting pushes (the played effects go on: off screen they still age).
func clear_pushes() -> void:
	_pushes.clear()


## Drops the waiting pushes and the played effects.
func clear() -> void:
	_pushes.clear()
	_plays.clear()


## Lays the ground flat, at the field's height (0), every cell read.
func flat() -> void:
	_heights = PackedFloat32Array()
	_heights.resize(ground_cells.x * ground_cells.y)
	_heights.fill(0.0)
	_unread = PackedByteArray()
	_unread.resize(ground_cells.x * ground_cells.y)
	_unread_count = 0
	_scan_from = 0
	_low = 0.0
	_high = 0.0


## Sets every cell's height at once: `values` holds cells.x × cells.y heights, row by row from -z to
## +z, each from -x to +x, metres from the field. Every cell counts as read.
func set_ground(values: PackedFloat32Array) -> void:
	assert(values.size() == ground_cells.x * ground_cells.y, "set_ground wants cells.x × cells.y heights")
	if values.size() == ground_cells.x * ground_cells.y:
		_heights = values.duplicate()
		_unread.fill(0)
		_unread_count = 0
		_scan_from = 0
		_find_range()


## A copy of the ground's heights, as set_ground takes them.
func heights() -> PackedFloat32Array:
	return _heights.duplicate()


## Where the middle of ground cell `x`, `z` is, in the field's space (y 0).
func ground_point(x: int, z: int) -> Vector3:
	return local_of(Vector2((float(x) + 0.5) / ground_cells.x, (float(z) + 0.5) / ground_cells.y))


## The ground's height under `local` (the field's space), between its four nearest cells.
func ground_at(local: Vector3) -> float:
	var uv := uv_of(local) * Vector2(ground_cells) - Vector2(0.5, 0.5)
	uv = uv.clamp(Vector2.ZERO, Vector2(ground_cells - Vector2i.ONE))
	var x0 := mini(int(uv.x), ground_cells.x - 2)
	var z0 := mini(int(uv.y), ground_cells.y - 2)
	var fx := uv.x - x0
	var fz := uv.y - z0
	var row := ground_cells.x
	var low := lerpf(_heights[z0 * row + x0], _heights[z0 * row + x0 + 1], fx)
	var high := lerpf(_heights[(z0 + 1) * row + x0], _heights[(z0 + 1) * row + x0 + 1], fx)
	return lerpf(low, high, fz)


## The lowest and the highest ground under the window (x, y). Heights set one by one only widen it,
## until the next move or set_ground works it out again.
func ground_range() -> Vector2:
	return Vector2(_low, _high)


func _find_range() -> void:
	_low = INF
	_high = -INF
	for h in _heights:
		_low = minf(_low, h)
		_high = maxf(_high, h)
	if _heights.is_empty():
		_low = 0.0
		_high = 0.0


## The ground's heights as an image for a shader (one channel, half floats, one texel a cell).
func ground_image() -> Image:
	var image := Image.create_from_data(ground_cells.x, ground_cells.y, false, Image.FORMAT_RF, _heights.to_byte_array())
	image.convert(Image.FORMAT_RH)
	return image
