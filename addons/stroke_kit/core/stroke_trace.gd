class_name StrokeTrace
extends RefCounted
## The way something that moves went in the last moments (a blade, a hand, a wheel), made into a simple line: the
## tremble of an animation would tear the stroke, so it is smoothed, and curved between one frame and the next.

## How much of the way is kept, in seconds.
var seconds := 0.2
## A step shorter than this (the world's units) moves the last place instead of adding one.
var least_step := 0.01

var _places := PackedVector3Array()
var _times := PackedFloat32Array()
var _begins := 0.0


func clear() -> void:
	_places.clear()
	_times.clear()
	_begins = 0.0


## It is in `place`, `now` (seconds of any clock that does not go back). Its oldest part is left behind.
func add(place: Vector3, now: float) -> void:
	var count := _places.size()
	if count > 1 and _places[count - 2].distance_to(place) < least_step:
		_places[-1] = place
		_times[-1] = now
	else:
		_places.append(place)
		_times.append(now)
	forget(now)


## Leaves behind what is older than `seconds` at `now`.
func forget(now: float) -> void:
	var oldest := now - seconds
	while _places.size() > 2 and _times[1] <= oldest:
		_begins += _places[0].distance_to(_places[1])
		_places.remove_at(0)
		_times.remove_at(0)
	if _places.size() >= 2 and _times[0] < oldest:
		# The tail moves on along the first piece: it does not jump from one place to the next.
		var share := clampf(inverse_lerp(_times[0], _times[1], oldest), 0.0, 1.0)
		var tail := _places[0].lerp(_places[1], share)
		_begins += _places[0].distance_to(tail)
		_places[0] = tail
		_times[0] = lerpf(_times[0], _times[1], share)


## The way it went, oldest first.
func line() -> StrokeLine:
	var count := _places.size()
	if count < 2:
		return StrokeLine.new()
	var soft := _places.duplicate()
	for i in range(1, count - 1):
		soft[i] = (_places[i - 1] + _places[i] * 2.0 + _places[i + 1]) * 0.25
	var steps := clampi((StrokeLine.MOST - 1) / (count - 1), 1, 8)
	var curved := PackedVector3Array()
	for i in count - 1:
		var before := soft[maxi(i - 1, 0)]
		var after := soft[mini(i + 2, count - 1)]
		for step in steps:
			curved.append(soft[i].cubic_interpolate(soft[i + 1], before, after, step / float(steps)))
	curved.append(soft[-1])
	return StrokeLine.through(curved, _begins)
