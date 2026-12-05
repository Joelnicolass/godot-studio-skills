class_name PostWaves
extends RefCounted
## The screen kicks of a PostStack, as plain data: up to RING_COUNT refraction rings that grow from
## a screen point and fade, and the lens pulse and colour fringes of the last kick that had them.
## [method fire] takes a free ring or the oldest; nothing is created per shot. [method step] ages
## them; [method rings], [method lens] and [method fringe_px] are what the pass draws.

## Rings the pass draws at once (rings[4] in post_feed.gdshaderinc).
const RING_COUNT := 4
## The shortest time a ring, pulse or fringe lasts (a kick set to 0 from code ends on its first step).
const MIN_S := 0.0001

var _kick: Array[PostKick] = []
var _age_s := PackedFloat32Array()
var _center := PackedVector2Array()
var _strength := PackedFloat32Array()
var _lens_kick: PostKick
var _lens_strength := 0.0
var _lens_age_s := 0.0
var _fringe_kick: PostKick
var _fringe_strength := 0.0
var _fringe_age_s := 0.0


func _init() -> void:
	_kick.resize(RING_COUNT)
	_age_s.resize(RING_COUNT)
	_center.resize(RING_COUNT)
	_strength.resize(RING_COUNT)


## Starts [param kick] at [param center] (screen UV, 0..1; not finite: no ring, only the lens pulse
## and the fringes) with [param strength] (1 = as authored). A free ring is taken, or the oldest.
func fire(center: Vector2, strength: float, kick: PostKick) -> void:
	if kick == null or not strength > 0.0:
		return
	if center.is_finite() and kick.ring_bend > 0.0:
		var slot := _free_ring()
		_kick[slot] = kick
		_age_s[slot] = 0.0
		_center[slot] = center
		_strength[slot] = strength
	if kick.lens_pulse != 0.0:
		_lens_kick = kick
		_lens_strength = strength
		_lens_age_s = 0.0
	if kick.fringe_px > 0.0:
		_fringe_kick = kick
		_fringe_strength = strength
		_fringe_age_s = 0.0


## Ages every ring, the pulse and the fringes by [param delta] seconds; those past their time end.
func step(delta: float) -> void:
	for i in RING_COUNT:
		if _kick[i] != null:
			_age_s[i] += delta
			if _age_s[i] >= _kick[i].ring_s:
				_kick[i] = null
	if _lens_kick != null:
		_lens_age_s += delta
		if _lens_age_s >= _lens_kick.lens_s:
			_lens_kick = null
	if _fringe_kick != null:
		_fringe_age_s += delta
		if _fringe_age_s >= _fringe_kick.fringe_s:
			_fringe_kick = null


## True while a ring, a lens pulse or colour fringes are on the screen.
func is_active() -> bool:
	return _lens_kick != null or _fringe_kick != null or _kick.any(_is_kick)


## Ends every ring, pulse and fringe at once.
func clear() -> void:
	for i in RING_COUNT:
		_kick[i] = null
	_lens_kick = null
	_fringe_kick = null


## The rings now, RING_COUNT of them: center (UV), radius and bend (screen heights); an empty slot
## is all zeros.
func rings() -> PackedVector4Array:
	var out := PackedVector4Array()
	out.resize(RING_COUNT)
	for i in RING_COUNT:
		var kick := _kick[i]
		if kick == null:
			continue
		var t := clampf(_age_s[i] / maxf(kick.ring_s, MIN_S), 0.0, 1.0)
		var grow: float = Tween.interpolate_value(0.0, 1.0, t, 1.0, kick.ring_transition, kick.ring_ease)
		var bend := kick.ring_bend * _strength[i] * (1.0 - t)
		out[i] = Vector4(_center[i].x, _center[i].y, kick.ring_radius * grow, bend)
	return out


## The lens pulse now (it fades linearly to 0).
func lens() -> float:
	if _lens_kick == null:
		return 0.0
	return _lens_kick.lens_pulse * _lens_strength * maxf(1.0 - _lens_age_s / maxf(_lens_kick.lens_s, MIN_S), 0.0)


## The colour fringes now, in pixels at 1080 lines (they fade linearly to 0).
func fringe_px() -> float:
	if _fringe_kick == null:
		return 0.0
	return (
		_fringe_kick.fringe_px * _fringe_strength * maxf(1.0 - _fringe_age_s / maxf(_fringe_kick.fringe_s, MIN_S), 0.0)
	)


func _free_ring() -> int:
	var oldest := 0
	for i in RING_COUNT:
		if _kick[i] == null:
			return i
		if _age_s[i] > _age_s[oldest]:
			oldest = i
	return oldest


func _is_kick(kick: PostKick) -> bool:
	return kick != null
