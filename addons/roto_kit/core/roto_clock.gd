class_name RotoClock
extends RefCounted

## When the steps of a rotoscoped look fall, as plain data: no node, no scene. Feed it the time that
## goes by with tick(); when a step falls, move what steps on by `moved_s`, all the time gone since
## the step before, so it keeps its speed. A Rotoscope node has one (`rotoscope.clock`); use one on
## its own to step anything else (a shader's time, a sprite, a camera shake):
##   var clock := RotoClock.new(preload("res://addons/roto_kit/presets/on_twos.tres"), rng)
##   if clock.tick(delta): time += clock.moved_s
## It never makes its own RandomNumberGenerator: a beat that draws numbers (random holds, jitter)
## needs `rng`. The same beat, seed and frame times give the same steps.

## A step falls when this little of its hold is left: frame times add up with rounding errors, and
## on twos at 60 frames a second each pose must hold 5 frames, not 6 and then 4.
const EARLY_S := 1e-6

## The beat: fps, holds, jitter. Null: a step every tick.
var beat: RotoBeat
## Where the random holds and the jitter get their numbers. Only needed when the beat draws any.
var rng: RandomNumberGenerator
## Seconds the last step moved on by: all the time gone since the step before.
var moved_s := 0.0
## Seconds gone since the last step: what the next one moves on by.
var since_step_s := 0.0
## Steps taken since it started (or restart()).
var steps_taken := 0

# Seconds left until the next step.
var _wait_s := 0.0
# At the start (or after restart()): the next tick steps, and its pose holds from that tick.
var _fresh := true
# Which hold of the pattern comes next.
var _turn := 0
var _warned_rng := false


func _init(with_beat: RotoBeat = null, with_rng: RandomNumberGenerator = null) -> void:
	beat = with_beat
	rng = with_rng


## Lets `delta` seconds go by. True when a step falls in them: then `moved_s` says how far to move
## on. However long the frame, it is one step at most; the beat goes on from there.
func tick(delta: float) -> bool:
	delta = maxf(delta, 0.0)
	since_step_s += delta
	_wait_s -= delta
	if beat != null and _wait_s > EARLY_S and not _fresh:
		return false
	var hold_s := _next_hold_s()
	_wait_s += hold_s
	# The first step, or fallen behind by more than a whole hold (a long frame, a pause): the beat
	# starts from now.
	if _fresh or _wait_s <= EARLY_S:
		_wait_s = hold_s
	_fresh = false
	_take_step()
	return true


## Takes a step now, wherever the beat is, and returns how far to move on (`moved_s`). The next step
## comes a whole hold later.
func step() -> float:
	_wait_s = _next_hold_s()
	_fresh = false
	_take_step()
	return moved_s


## Starts the beat again: the next tick steps, the pattern from its first hold. The time gone since
## the last step is kept (that step moves on by it), so restarting never loses time.
func restart() -> void:
	_wait_s = 0.0
	_fresh = true
	_turn = 0
	steps_taken = 0


## How many steps the next pose holds. It moves the pattern on, and with random holds it draws from
## `rng`.
func next_hold() -> int:
	if beat == null:
		return 1
	if beat.holds == RotoBeat.Holds.PATTERN:
		if beat.pattern.is_empty():
			return 1
		var steps := maxi(beat.pattern[_turn % beat.pattern.size()], 1)
		_turn += 1
		return steps
	if beat.max_hold <= 1 or beat.hold_chance <= 0.0 or not _has_rng():
		return 1
	var steps := 1
	while steps < beat.max_hold and rng.randf() < beat.hold_chance:
		steps += 1
	return steps


## The seconds the next `count` poses hold, without moving this clock on: for a preview. Random
## holds and jitter draw from `with_rng` when given (it moves on); otherwise from this clock's `rng`,
## whose state is put back after, so these are the very holds the next steps will take.
func upcoming_holds_s(count: int, with_rng: RandomNumberGenerator = null) -> PackedFloat32Array:
	var draws := with_rng if with_rng != null else rng
	var state := rng.state if with_rng == null and rng != null else 0
	var preview := RotoClock.new(beat, draws)
	preview._turn = _turn
	preview._warned_rng = true
	var holds := PackedFloat32Array()
	for i in count:
		holds.append(preview._next_hold_s())
	if with_rng == null and rng != null:
		rng.state = state
	return holds


func _take_step() -> void:
	moved_s = since_step_s
	since_step_s = 0.0
	steps_taken += 1


# Seconds the next pose holds: its steps over fps, moved by the jitter.
func _next_hold_s() -> float:
	if beat == null:
		return 0.0
	var hold_s := next_hold() / beat.fps
	if beat.jitter > 0.0 and _has_rng():
		hold_s *= 1.0 + rng.randf_range(-beat.jitter, beat.jitter)
	return hold_s


func _has_rng() -> bool:
	if rng != null:
		return true
	if not _warned_rng:
		_warned_rng = true
		push_error("RotoClock: the beat draws random numbers (random holds, jitter) and the clock has no rng.")
	return false
