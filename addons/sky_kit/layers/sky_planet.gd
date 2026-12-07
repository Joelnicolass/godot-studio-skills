@tool
@icon("res://addons/sky_kit/icons/sky_planet.svg")
class_name SkyPlanet
extends SkyLayer
## A body: a planet or a big moon hanging in the sky, lit by the sun with a dark side and a glowing
## rim, with bands (a gas giant) or a surface map, and a ring that passes in front of it and behind
## it, in its shadow. It sits at a fixed place and can turn with the stars.

## Its direction from -Z toward +X, in degrees.
@export_range(-180.0, 180.0, 0.1, "suffix:°") var azimuth := -40.0:
	set(value):
		azimuth = value
		emit_changed()
## How high over the horizon, in degrees.
@export_range(-90.0, 90.0, 0.1, "suffix:°") var elevation := 30.0:
	set(value):
		elevation = value
		emit_changed()
## How wide it looks, in degrees.
@export_range(0.5, 120.0, 0.1, "suffix:°") var size := 18.0:
	set(value):
		size = value
		emit_changed()
## How much it turns with the stars: 0 still.
@export_range(0.0, 1.0, 0.01) var turn := 0.0:
	set(value):
		turn = value
		emit_changed()
## Its lit side's colour.
@export var color := Color(0.85, 0.7, 0.55):
	set(value):
		color = value
		emit_changed()
## Its dark side's colour (city lights, a faint glow).
@export var night_color := Color(0.0, 0.0, 0.0):
	set(value):
		night_color = value
		emit_changed()
## A map of its surface (equirectangular). Empty: its colour, with bands.
@export var surface: Texture2D:
	set(value):
		surface = value
		emit_changed()
## How much it turns on itself, as a share of a turn.
@export_range(0.0, 1.0, 0.001) var spin := 0.0:
	set(value):
		spin = value
		emit_changed()
## How marked its bands are, with no surface map: 0 none (a rock), 1 a gas giant.
@export_range(0.0, 1.0, 0.01) var bands := 0.6:
	set(value):
		bands = value
		emit_changed()
## How many bands.
@export_range(1.0, 80.0, 0.1) var band_count := 18.0:
	set(value):
		band_count = value
		emit_changed()
## The colour of its air, glowing at its rim.
@export var air := Color(0.55, 0.7, 1.0):
	set(value):
		air = value
		emit_changed()
## How much the air glows: 0 none.
@export_range(0.0, 4.0, 0.01) var air_amount := 0.6:
	set(value):
		air_amount = value
		emit_changed()
## A ring around it.
@export var ring := true:
	set(value):
		ring = value
		emit_changed()
## Where the ring starts, in the planet's radii.
@export_range(1.0, 6.0, 0.01) var ring_inner := 1.4:
	set(value):
		ring_inner = value
		emit_changed()
## Where the ring ends, in the planet's radii.
@export_range(1.0, 8.0, 0.01) var ring_outer := 2.3:
	set(value):
		ring_outer = value
		emit_changed()
## How open the ring is to the eye, in degrees: 0 edge on, 90 face on.
@export_range(0.0, 90.0, 0.1, "suffix:°") var ring_tilt := 18.0:
	set(value):
		ring_tilt = value
		emit_changed()
## How the ring leans, in degrees.
@export_range(-180.0, 180.0, 0.1, "suffix:°") var ring_roll := -15.0:
	set(value):
		ring_roll = value
		emit_changed()
## The ring's colour; its alpha is how much it covers.
@export var ring_color := Color(0.85, 0.78, 0.65, 0.8):
	set(value):
		ring_color = value
		emit_changed()
## How bright its lit side is.
@export_range(0.0, 16.0, 0.01, "or_greater") var energy := 1.2:
	set(value):
		energy = value
		emit_changed()
## How much it shows while the sun is up.
@export_range(0.0, 1.0, 0.01) var day_visibility := 0.4:
	set(value):
		day_visibility = value
		emit_changed()
## Shown below the horizon too.
@export var below_horizon := false:
	set(value):
		below_horizon = value
		emit_changed()
## Another planet for each number.
@export var pattern := 0:
	set(value):
		pattern = value
		emit_changed()


func _sky_include() -> String:
	return "res://addons/sky_kit/shaders/layers/sky_planet.gdshaderinc"


func _sky_uniforms() -> PackedStringArray:
	var out := PackedStringArray(
		[
			"azimuth",
			"elevation",
			"size",
			"turn",
			"color",
			"night_color",
			"bands",
			"band_count",
			"air",
			"air_amount",
			"ring",
			"ring_inner",
			"ring_outer",
			"ring_tilt",
			"ring_roll",
			"ring_color",
			"energy",
			"day_visibility",
			"below_horizon",
			"pattern",
		]
	)
	if surface != null:
		out.append_array(["surface", "spin"])
	return out


func _sky_texture_hint(_property: String) -> String:
	return "source_color, filter_linear_mipmap, repeat_enable"


func _sky_code(p: String) -> String:
	var lines := PackedStringArray()
	# Turning with the stars: the planet's place turns the other way around the pole.
	lines.append(
		"vec3 center = skykit_turn(skykit_direction({p}azimuth, {p}elevation), sk.pole, sk.stars_turn * {p}turn);"
	)
	var surface_value := "vec4(0.0, 0.0, 0.0, -1.0)"
	if surface != null:
		lines.append("vec2 surface_uv = skykit_planet_uv(sk.dir, center, {p}size, {p}spin);")
		lines.append("vec4 surface_seen = vec4(0.0, 0.0, 0.0, -1.0);")
		lines.append("if (surface_uv.x >= 0.0) {")
		lines.append("	surface_seen = vec4(skykit_rgb(textureLod({p}surface, surface_uv, 0.0).rgb), 1.0);")
		lines.append("}")
		surface_value = "surface_seen"
	var args := PackedStringArray(
		[
			"center",
			"{p}size",
			"skykit_rgb({p}color.rgb)",
			"skykit_rgb({p}night_color.rgb)",
			surface_value,
			"{p}bands",
			"{p}band_count",
			"skykit_rgb({p}air.rgb)",
			"{p}air_amount",
			"{p}ring",
			"{p}ring_inner",
			"{p}ring_outer",
			"{p}ring_tilt",
			"{p}ring_roll",
			"skykit_rgb({p}ring_color.rgb)",
			"{p}ring_color.a",
			"{p}energy",
			"{p}day_visibility",
			"{p}below_horizon",
			"float({p}pattern) * 3.7",
		]
	)
	lines.append("skykit_planet_draw(sk, %s);" % ", ".join(args))
	return "\n".join(lines).format({"p": p})
