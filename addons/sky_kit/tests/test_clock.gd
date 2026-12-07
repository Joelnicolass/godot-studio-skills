extends "res://addons/sky_kit/tests/sky_test.gd"

## SkyClock: where the sun, the moon and the stars are, by the hour, the place and the season.


func test_sun_path_at_an_equinox() -> void:
	var clock := SkyClock.new()
	clock.latitude = 35.0
	clock.hour = 12.0
	var noon := clock.sun_direction()
	check(is_equal_approx(rad_to_deg(asin(noon.y)), 55.0), "at noon it is 90 - latitude high: %s" % noon)
	check(absf(noon.x) < 1e-5 and noon.z > 0.0, "south of the zenith (+Z, north is -Z): %s" % noon)
	clock.hour = 6.0
	var rise := clock.sun_direction()
	check(absf(rise.y) < 1e-5 and rise.x > 0.99, "it rises in the east (+X): %s" % rise)
	clock.hour = 18.0
	var down := clock.sun_direction()
	check(absf(down.y) < 1e-5 and down.x < -0.99, "it sets in the west: %s" % down)
	var highest := -INF
	var at := 0.0
	for i in 48:
		clock.hour = i * 0.5
		if clock.sun_direction().y > highest:
			highest = clock.sun_direction().y
			at = clock.hour
	check(at == 12.0, "highest at noon, not %s" % at)
	clock.hour = 0.0
	check(clock.sun_direction().y < -0.8, "under the ground at midnight")
	check(not clock.is_day(), "night at midnight")
	clock.hour = 9.0
	check(clock.is_day(), "day at nine")


func test_north_turns_the_sky() -> void:
	var clock := SkyClock.new()
	clock.north = 90.0
	clock.hour = 6.0
	var rise := clock.sun_direction()
	check(rise.z > 0.99, "north toward +X: it rises toward +Z: %s" % rise)
	var pole := clock.pole()
	check(pole.x > 0.8 and pole.y > 0.5, "and the pole leans toward +X: %s" % pole)
	clock.latitude = -30.0
	clock.north = 0.0
	clock.hour = 12.0
	check(clock.sun_direction().z < 0.0, "south of the equator the noon sun is to the north")
	check(clock.pole().y < 0.0, "and the north pole is under the ground")


func test_seasons_and_sunrise() -> void:
	var clock := SkyClock.new()
	check(is_equal_approx(clock.sunrise(), 6.0) and is_equal_approx(clock.sunset(), 18.0), "12 hours at an equinox")
	clock.season = 23.44
	check(
		clock.sunrise() < 5.2 and clock.sunset() > 18.8,
		"long summer days: %s to %s" % [clock.sunrise(), clock.sunset()]
	)
	clock.hour = clock.sunrise()
	check(absf(clock.sun_direction().y) < 1e-4, "sunrise() is when it crosses the horizon: %s" % clock.sun_direction())
	clock.hour = 12.0
	var summer := clock.sun_direction().y
	clock.season = -23.44
	check(clock.sun_direction().y < summer, "a lower noon in winter")
	check(clock.sunrise() > 6.8, "a late winter sunrise: %s" % clock.sunrise())
	clock.latitude = 80.0
	clock.season = 23.44
	check(clock.sunrise() == 0.0 and clock.sunset() == 24.0, "the midnight sun far north")
	clock.season = -23.44
	check(clock.sunrise() == 12.0, "and no sunrise in its winter")


func test_palette_hour() -> void:
	var clock := SkyClock.new()
	clock.season = 20.0
	for pair in [[clock.sunrise(), 6.0], [12.0, 12.0], [clock.sunset(), 18.0]]:
		clock.hour = pair[0]
		check(
			is_equal_approx(clock.palette_hour(), pair[1]),
			"%s reads as %s: %s" % [pair[0], pair[1], clock.palette_hour()]
		)
	var night_middle := fposmod(clock.sunset() + (24.0 - (clock.sunset() - clock.sunrise())) * 0.5, 24.0)
	clock.hour = night_middle
	check(
		is_equal_approx(fposmod(clock.palette_hour(), 24.0), 0.0) or is_equal_approx(clock.palette_hour(), 24.0),
		"the middle of the night reads as midnight: %s" % clock.palette_hour()
	)
	var last := -1.0
	var climbs := true
	for i in range(1, 48):
		clock.hour = i * 0.5
		var h := clock.palette_hour()
		if h < last and not (last > 23.0 and h < 1.0):
			climbs = false
		last = h
	check(climbs, "it only goes forward")


func test_moon_follows_its_phase() -> void:
	var clock := SkyClock.new()
	clock.moon_start = 0.5
	clock.hour = 12.0
	check(is_equal_approx(clock.moon_phase(), 0.5), "full at noon on day 0")
	check(clock.moon_direction().is_equal_approx(-clock.sun_direction()), "a full moon is opposite the sun")
	check(is_equal_approx(clock.moon_lit(), 1.0), "and all lit")
	clock.day = 15
	check(clock.moon_phase() > 0.95 or clock.moon_phase() < 0.05, "new about 15 days later: %s" % clock.moon_phase())
	check(clock.moon_lit() < 0.03, "and dark")
	clock.moon_start = 0.0
	clock.day = 0
	check(clock.moon_direction().distance_to(clock.sun_direction()) < 1e-4, "a new moon is beside the sun")
	clock.day = 7
	var first_quarter := clock.moon_phase()
	check(absf(first_quarter - 0.25) < 0.02, "a first quarter a week on: %s" % first_quarter)
	clock.hour = 18.0
	var quarter := clock.moon_direction()
	check(absf(quarter.x) < 0.15 and quarter.y > 0.8, "near its highest at sunset: %s" % quarter)


func test_stars_turn_with_the_sun() -> void:
	var clock := SkyClock.new()
	clock.latitude = 50.0
	for h in [7.0, 12.0, 15.5]:
		clock.hour = h
		var before := clock.sun_direction()
		var turn := clock.stars_turn()
		clock.hour = h + 1.0
		var after := clock.sun_direction()
		var moved := before.rotated(clock.pole(), clock.stars_turn() - turn)
		check(
			rad_to_deg(moved.angle_to(after)) < 0.1,
			(
				"an hour of the stars' turn moves the sun as an hour does (at %s): %s"
				% [h, rad_to_deg(moved.angle_to(after))]
			)
		)
	check(clock.pole().rotated(clock.pole(), 1.0).is_equal_approx(clock.pole()), "the pole stays")
	clock.hour = 12.0
	var today := clock.stars_turn()
	clock.day = 1
	check(
		absf(rad_to_deg(wrapf(clock.stars_turn() - today, -PI, PI)) + SkyClock.SIDEREAL_DEGREES) < 1e-3,
		"a day on, the stars are a degree further"
	)


func test_time_runs_and_syncs() -> void:
	var clock := SkyClock.new()
	clock.day_length = 240.0
	clock.hour = 12.0
	clock.advance(120.0)
	check(
		clock.day == 1 and is_equal_approx(clock.hour, 0.0),
		"half a day from noon is the next midnight: %s %s" % [clock.day, clock.hour]
	)
	clock.advance(240.0 * 3.25)
	check(
		clock.day == 4 and is_equal_approx(clock.hour, 6.0),
		"three days and a quarter on: %s %s" % [clock.day, clock.hour]
	)
	var a := SkyClock.new()
	var b := SkyClock.new()
	a.day_length = 100.0
	b.day_length = 100.0
	b.hour = 3.0
	b.day = 9
	a.set_elapsed(1234.5, 8.0)
	b.set_elapsed(1234.5, 8.0)
	check(a.day == b.day and is_equal_approx(a.hour, b.hour), "the same seconds, the same sky")
	check(
		a.day == 12 and is_equal_approx(a.hour, fposmod(8.0 + 1234.5 / 100.0 * 24.0, 24.0)),
		"counted from the start: %s %s" % [a.day, a.hour]
	)
	clock.hour = 25.5
	check(is_equal_approx(clock.hour, 1.5), "the hour wraps")
