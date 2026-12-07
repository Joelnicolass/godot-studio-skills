@tool
class_name SkyClock
extends RefCounted
## The sky's clock, as pure data: the hour and the day, and from them where the sun, the moon and
## the stars are, for a place (its latitude) and a season. A SkyDayCycle keeps one (its core) and
## moves the lights with it; the same seconds give the same sky on every machine (set_elapsed), so
## players share it.
##
## Directions point toward the body, in the world: up is +Y, north is -Z turned by [member north]
## degrees toward +X, east is to its right. The sun rises in the east, is highest at 12:00 (south of
## the zenith north of the tropics) and sets in the west. The moon follows it by its phase: new
## beside the sun, full opposite it.

## Days from one new moon to the next.
const LUNAR_DAYS := 29.53
## How much farther the stars turn each day than the sun, in degrees (a sidereal day is shorter).
const SIDEREAL_DEGREES := 0.9856

## The hour, from 0 up to 24 (it wraps; set it to jump).
var hour := 12.0:
	set(value):
		hour = fposmod(value, 24.0)
## Whole days since the start.
var day := 0
## How long a whole day lasts in the game, in seconds.
var day_length := 600.0
## The place's latitude, in degrees: 0 the equator, 90 the north pole, negative south.
var latitude := 35.0
## How far north of the equator the sun is these days, in degrees: 0 an equinox, 23.44 the northern
## summer's solstice, -23.44 its winter's.
var season := 0.0
## Where north is, in degrees from -Z toward +X.
var north := 0.0
## The moon's phase at noon on day 0: 0 new, 0.25 the first quarter, 0.5 full.
var moon_start := 0.5
## Days from one new moon to the next.
var month_days := LUNAR_DAYS


## Moves the clock on by `seconds` of game time.
func advance(seconds: float) -> void:
	var total := hour + seconds / maxf(day_length, 0.001) * 24.0
	var whole := floori(total / 24.0)
	day += whole
	hour = total - whole * 24.0


## Sets the clock from the seconds since a shared start that began at `start_hour` on day 0: every
## machine that gives it the same seconds sees the same sky.
func set_elapsed(seconds: float, start_hour := 12.0) -> void:
	var total := start_hour + seconds / maxf(day_length, 0.001) * 24.0
	day = floori(total / 24.0)
	hour = total - day * 24.0


## Days since the start, with the hour as a fraction.
func days() -> float:
	return day + hour / 24.0


## Toward the sun.
func sun_direction() -> Vector3:
	return direction((hour - 12.0) * 15.0, season)


## The moon's phase now: 0 new, 0.5 full.
func moon_phase() -> float:
	return fposmod(moon_start + (days() - 0.5) / maxf(month_days, 0.001), 1.0)


## Toward the moon: it trails the sun by its phase (full: opposite it, rising at sunset), on the
## sun's path when new and on the opposite season's when full.
func moon_direction() -> Vector3:
	var phase := moon_phase()
	return direction((hour - 12.0) * 15.0 - phase * 360.0, season * cos(phase * TAU))


## The sky's pole: the axis the sky turns around (toward the north celestial pole).
func pole() -> Vector3:
	var lat := deg_to_rad(latitude)
	return Vector3(0.0, sin(lat), -cos(lat)).rotated(Vector3.UP, -deg_to_rad(north))


## How far the stars turned around [method pole], in radians from where they are at noon on day 0
## (wrapped to one turn): negative turns them the way the sky goes, east to west.
func stars_turn() -> float:
	return -fposmod(deg_to_rad((hour - 12.0) * 15.0 + days() * SIDEREAL_DEGREES), TAU)


## True while the sun is over the horizon.
func is_day() -> bool:
	return sun_direction().y > 0.0


## How much of the moon's face is lit, 0 (new) to 1 (full).
func moon_lit() -> float:
	return 0.5 - 0.5 * cos(moon_phase() * TAU)


## The hour the sun rises today (0 if it never sets, 12 if it never rises).
func sunrise() -> float:
	var lat := deg_to_rad(clampf(latitude, -89.9, 89.9))
	var dec := deg_to_rad(season)
	var cos_h := -tan(lat) * tan(dec)
	if cos_h <= -1.0:
		return 0.0
	if cos_h >= 1.0:
		return 12.0
	return 12.0 - rad_to_deg(acos(cos_h)) / 15.0


## The hour the sun sets today.
func sunset() -> float:
	return 24.0 - sunrise()


## The hour as a palette reads it: sunrise at 6, noon at 12, sunset at 18, whatever the season and
## the latitude, so one palette fits a long summer day and a short winter one.
func palette_hour() -> float:
	var rise := sunrise()
	var down := sunset()
	if hour >= rise and hour <= 12.0:
		return 6.0 + (hour - rise) / maxf(12.0 - rise, 0.001) * 6.0
	if hour > 12.0 and hour <= down:
		return 12.0 + (hour - 12.0) / maxf(down - 12.0, 0.001) * 6.0
	var night := 24.0 - (down - rise)
	var into := hour - down if hour > down else hour + 24.0 - down
	return fposmod(18.0 + into / maxf(night, 0.001) * 12.0, 24.0)


## Toward a body at an hour angle (degrees, 0 when it is highest, negative before) and a declination
## (degrees north of the sky's equator), seen from [member latitude].
func direction(hour_angle: float, declination: float) -> Vector3:
	var h := deg_to_rad(hour_angle)
	var dec := deg_to_rad(declination)
	var lat := deg_to_rad(latitude)
	var east := -cos(dec) * sin(h)
	var to_north := cos(lat) * sin(dec) - sin(lat) * cos(dec) * cos(h)
	var up := sin(lat) * sin(dec) + cos(lat) * cos(dec) * cos(h)
	return Vector3(east, up, -to_north).normalized().rotated(Vector3.UP, -deg_to_rad(north))
