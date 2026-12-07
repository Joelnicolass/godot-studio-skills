extends "res://addons/sky_kit/tests/sky_test.gd"

## SkyAir: what the air leaves of a light, by how high it is.


func test_light_through_the_air() -> void:
	var up := SkyAir.through(Vector3.UP)
	check(up.r > 0.85 and up.r <= 1.0 and up.b > 0.6, "most of the light comes through from overhead: %s" % up)
	check(up.r > up.g and up.g > up.b, "the blue is scattered most: %s" % up)
	var low := SkyAir.through(toward(3.0, 0.0))
	check(low.r < up.r and low.b < up.b * 0.3, "near the horizon much less, the blue nearly gone: %s" % low)
	check(low.r > low.g * 1.5, "so it is orange: %s" % low)
	check(SkyAir.through(toward(-10.0, 0.0)) == Color(0.0, 0.0, 0.0), "none from under the ground")
	var thick := SkyAir.through(toward(20.0, 0.0), 1.0, 4.0)
	check(thick.r < SkyAir.through(toward(20.0, 0.0)).r, "more haze, less light")


func test_light_for_a_lamp() -> void:
	var noon := SkyAir.light(Vector3.UP)
	var color: Color = noon["color"]
	check(
		is_equal_approx(maxf(color.r, maxf(color.g, color.b)), 1.0), "the colour's brightest channel is 1: %s" % color
	)
	check(
		absf(float(noon["energy"]) - SkyAir.through(Vector3.UP).r) < 1e-5, "the energy is what comes through: %s" % noon
	)
	var low := SkyAir.light(toward(4.0, 90.0))
	check(float(low["energy"]) < float(noon["energy"]), "weaker low")
	check((low["color"] as Color).b < color.b, "and warmer")
	var gone := SkyAir.light(Vector3.DOWN)
	check(float(gone["energy"]) == 0.0, "none from below")
