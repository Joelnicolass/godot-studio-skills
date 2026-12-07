@tool
class_name SkyForecast
extends RefCounted
## The weather as pure data: the cloud cover and the storm, now and on their way to new values, and
## the lightning a storm throws. Everything is a function of the seconds since a shared start
## ([member time]) and a seed ([member strike_seed], a number): two machines with the same seed, the
## same seconds and the same [method change_to] calls see the same weather and the same strikes,
## with no message for each strike. A SkyWeather keeps one (its core) and writes it to the sky.
##
## Lightning: time is cut into windows of [constant WINDOW] seconds and a window holds one strike at
## most, with a chance from the storm then and [member strikes_per_minute]. Where it falls, how far
## and how it flickers come from hashes of the seed and the window, not from a random number
## generator, so the strikes of any moment are known without playing the ones before.

## Seconds per lightning window: a window holds one strike at most.
const WINDOW := 0.5
## Metres a second: how fast thunder travels.
const SOUND_MPS := 343.0
## The most pulses a strike flickers with.
const MAX_PULSES := 4

## Seconds since the shared start (set it to sync, [method advance] it to play).
var time := 0.0
## The number every strike comes from: the same seed, the same strikes.
var strike_seed := 0
## Strikes a minute at a full storm (fewer as the storm eases).
var strikes_per_minute := 6.0
## Below this storm there is no lightning.
var lightning_from := 0.35
## How near a strike can fall, in metres.
var near_m := 800.0
## How far, in metres. Most fall far (there is more sky far away).
var far_m := 12000.0
## How high a flash is, in metres: a bolt reaches from about there to the ground.
var flash_height_m := 1500.0

var _cover_from := 0.5
var _cover_to := 0.5
var _storm_from := 0.0
var _storm_to := 0.0
var _change_start := 0.0
var _change_seconds := 0.0
# The change before a later one, until that one starts: cover from, to, storm from, to, start,
# seconds (empty: none).
var _before: Array[float] = []
var _manual: Array[Dictionary] = []


## Moves the clock on by `seconds`.
func advance(seconds: float) -> void:
	time += seconds


## Sets the clock to the seconds since the shared start.
func set_elapsed(seconds: float) -> void:
	time = seconds


## The cloud cover now: 0 clear, 0.5 every cloud deck as it is set, 1 overcast.
func cover() -> float:
	return cover_at(time)


## The storm now, 0 (calm) to 1 (a full storm).
func storm() -> float:
	return storm_at(time)


## How far a cloud cover shuts the sun's light out: 0 up to a cover of 0.5 (every deck as it is
## set), 1 at a cover of 1.
static func overcast(cover_now: float) -> float:
	return clampf((cover_now - 0.5) * 2.0, 0.0, 1.0)


## The cloud cover at `at` seconds.
func cover_at(at: float) -> float:
	if at < _change_start and not _before.is_empty():
		return lerpf(_before[0], _before[1], _progress_of(at, _before[4], _before[5]))
	return lerpf(_cover_from, _cover_to, _progress_of(at, _change_start, _change_seconds))


## The storm at `at` seconds.
func storm_at(at: float) -> float:
	if at < _change_start and not _before.is_empty():
		return lerpf(_before[2], _before[3], _progress_of(at, _before[4], _before[5]))
	return lerpf(_storm_from, _storm_to, _progress_of(at, _change_start, _change_seconds))


## Sets the cover and the storm at once, from now on.
func set_now(cover_now: float, storm_now: float) -> void:
	_cover_from = clampf(cover_now, 0.0, 1.0)
	_cover_to = _cover_from
	_storm_from = clampf(storm_now, 0.0, 1.0)
	_storm_to = _storm_from
	_change_start = time
	_change_seconds = 0.0
	_before = []


## Takes the cover and the storm to new values over `seconds`, starting at `start` seconds of the
## shared clock (negative: now). Machines that make the same call see the same change. Until a later
## start the weather goes on as it was (one change kept: a second call for later replaces it).
func change_to(cover_to: float, storm_to: float, seconds: float, start := -1.0) -> void:
	var begin := time if start < 0.0 else start
	var cover_then := cover_at(begin)
	var storm_then := storm_at(begin)
	_before = []
	if begin > time:
		_before = [_cover_from, _cover_to, _storm_from, _storm_to, _change_start, _change_seconds]
	_cover_from = cover_then
	_storm_from = storm_then
	_cover_to = clampf(cover_to, 0.0, 1.0)
	_storm_to = clampf(storm_to, 0.0, 1.0)
	_change_start = begin
	_change_seconds = maxf(seconds, 0.0)


## The strike of window `index`, or an empty Dictionary. A strike has: start (seconds), toward (a
## unit Vector3 toward its flash), distance (metres), pulses (1 to MAX_PULSES) and key (its window).
func strike_in(index: int) -> Dictionary:
	var start := (index + _unit(index, 0) * 0.5) * WINDOW
	var chance := strikes_per_minute / 60.0 * WINDOW * smoothstep(lightning_from, 1.0, storm_at(start))
	if chance <= 0.0 or _unit(index, 1) >= chance:
		return {}
	var azimuth := _unit(index, 2) * TAU
	# Spread evenly over the ground around: more of them far away.
	var distance := lerpf(near_m, maxf(far_m, near_m), sqrt(_unit(index, 3)))
	return {
		"start": start,
		"toward": toward_flash(azimuth, distance),
		"distance": distance,
		"pulses": 1 + int(_unit(index, 4) * MAX_PULSES) % MAX_PULSES,
		"key": index,
	}


## The strikes that start at `from` seconds or later and before `to`, oldest first (manual ones too).
func strikes_between(from: float, to: float) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if to <= from:
		return out
	for index in range(floori(from / WINDOW), floori(to / WINDOW) + 1):
		var strike := strike_in(index)
		if not strike.is_empty() and strike["start"] >= from and strike["start"] < to:
			out.append(strike)
	for strike in _manual:
		if strike["start"] >= from and strike["start"] < to:
			out.append(strike)
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["start"] < b["start"])
	return out


## A strike now, of the game's own (a scripted one): toward `toward` (zero: a direction from the
## seed) at `distance` metres (negative: from the seed). Only this machine sees it, unless every
## machine makes the same call. Returns it.
func strike(toward := Vector3.ZERO, distance := -1.0) -> Dictionary:
	var key := -1 - _manual.size()
	var far := distance if distance > 0.0 else lerpf(near_m, maxf(far_m, near_m), sqrt(_unit(key, 3)))
	var dir := toward.normalized() if toward.length_squared() > 0.0 else toward_flash(_unit(key, 2) * TAU, far)
	var made := {
		"start": time,
		"toward": dir,
		"distance": far,
		"pulses": 1 + int(_unit(key, 4) * MAX_PULSES) % MAX_PULSES,
		"key": key
	}
	_manual.append(made)
	# Old ones go: a flash lasts about a second.
	while not _manual.is_empty() and time - float(_manual[0]["start"]) > 4.0:
		_manual.pop_front()
	return made


## The flash at `at` seconds: xyz toward it (its length 1 + its distance in km, for a sky that draws
## the bolt), w how bright it is, 0 to 1 (0: none).
func flash_at(at: float) -> Vector4:
	var best := 0.0
	var best_strike := {}
	var last := floori(at / WINDOW)
	var candidates: Array[Dictionary] = []
	for index in range(last - 3, last + 1):
		var strike := strike_in(index)
		if not strike.is_empty():
			candidates.append(strike)
	candidates.append_array(_manual)
	for strike in candidates:
		var bright := brightness(strike, at)
		if bright > best:
			best = bright
			best_strike = strike
	if best_strike.is_empty():
		return Vector4(0.0, 1.0, 0.0, 0.0)
	var toward: Vector3 = best_strike["toward"] * (1.0 + float(best_strike["distance"]) / 1000.0)
	return Vector4(toward.x, toward.y, toward.z, best)


## The flash now.
func flash() -> Vector4:
	return flash_at(time)


## How bright a strike is at `at` seconds, 0 to 1: a few short pulses, the first the brightest,
## dimmer the farther it falls.
func brightness(strike: Dictionary, at: float) -> float:
	var since := at - float(strike["start"])
	if since < 0.0 or since > 2.0:
		return 0.0
	var key: int = strike["key"]
	var near := (
		1.0 - 0.65 * clampf(inverse_lerp(near_m, maxf(far_m, near_m + 1.0), float(strike["distance"])), 0.0, 1.0)
	)
	var begin := 0.0
	var out := 0.0
	for i in int(strike["pulses"]):
		var length := 0.04 + 0.08 * _unit(key, 10 + i)
		var peak := 1.0 if i == 0 else 0.5 + 0.4 * _unit(key, 20 + i)
		var t := since - begin
		if t >= 0.0:
			# At once (a return stroke takes microseconds), then a quick fade.
			out = maxf(out, peak * exp(-t / length))
		begin += length + 0.05 + 0.12 * _unit(key, 30 + i)
	return clampf(out * near, 0.0, 1.0)


## Seconds until a strike's thunder is heard where it is seen from.
static func thunder_delay(distance: float) -> float:
	return distance / SOUND_MPS


## Toward a flash at `azimuth` (radians from -Z toward +X) and `distance` metres, at
## [member flash_height_m] / 2 over the ground.
func toward_flash(azimuth: float, distance: float) -> Vector3:
	var elevation := atan2(flash_height_m * 0.5, maxf(distance, 1.0))
	return Vector3(sin(azimuth) * cos(elevation), sin(elevation), -cos(azimuth) * cos(elevation))


static func _progress_of(at: float, start: float, seconds: float) -> float:
	if seconds <= 0.0:
		return 1.0 if at >= start else 0.0
	return smoothstep(0.0, 1.0, (at - start) / seconds)


# A number in [0, 1) from the seed, a window and a salt: the same on every machine.
func _unit(index: int, salt: int) -> float:
	var x := _mix(strike_seed)
	x = _mix(x ^ (index & 0x7FFFFFFF) ^ ((index >> 31) & 0x7FFFFFFF))
	x = _mix(x + salt * 0x9E37)
	return float(x & 0xFFFFFF) / 16777216.0


static func _mix(value: int) -> int:
	var x := value & 0x7FFFFFFF
	x = ((x >> 16) ^ x) * 0x45D9F3B & 0x7FFFFFFF
	x = ((x >> 16) ^ x) * 0x45D9F3B & 0x7FFFFFFF
	return ((x >> 16) ^ x) & 0x7FFFFFFF
