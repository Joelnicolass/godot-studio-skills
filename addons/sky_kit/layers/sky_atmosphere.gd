@tool
@icon("res://addons/sky_kit/icons/sky_atmosphere.svg")
class_name SkyAtmosphere
extends SkyLayer
## A background: the sky's colour from the sun's light through the air, as on Earth. The blue of the
## day, the white haze around the sun, the orange of a sunset, the deep blue after it and the dark of
## the night all come from where the sun is: move the sun and the sky follows. The moon lights it
## faintly at night (its light's energy: no moon light, no moonlit sky). Tint the air for another
## planet.
##
## It marches the light through the air for every pixel (shaders/layers/sky_atmosphere.gdshaderinc):
## [member steps] sets the cost. The reflections use half.

## The air's colour: white is Earth's blue; a tint makes another planet's sky.
@export var air_tint := Color.WHITE:
	set(value):
		air_tint = value
		emit_changed()
## How much air: more is a deeper, more orange sunset and a paler noon.
@export_range(0.0, 10.0, 0.01, "or_greater") var air_density := 1.0:
	set(value):
		air_density = value
		emit_changed()
## The haze's (dust, water) colour.
@export var haze_tint := Color.WHITE:
	set(value):
		haze_tint = value
		emit_changed()
## How much haze: more is a whiter sky and a bigger glow around the sun.
@export_range(0.0, 20.0, 0.01, "or_greater") var haze_density := 1.0:
	set(value):
		haze_density = value
		emit_changed()
## How high the haze reaches, in km.
@export_range(0.1, 10.0, 0.01, "suffix:km") var haze_height := 1.2:
	set(value):
		haze_height = value
		emit_changed()
## How much the haze sends the light forward: the glow around the sun (0 none, 0.98 a tight one).
@export_range(0.0, 0.98, 0.01) var haze_forward := 0.8:
	set(value):
		haze_forward = value
		emit_changed()
## The ozone: the deep blue overhead after sunset.
@export_range(0.0, 5.0, 0.01) var ozone := 1.0:
	set(value):
		ozone = value
		emit_changed()
## The light that scatters more than once: a softer, brighter sky.
@export_range(0.0, 4.0, 0.01) var multiple := 1.0:
	set(value):
		multiple = value
		emit_changed()
## How high the eye is, in km (a plane, a mountain): the horizon's air thins.
@export_range(0.0, 50.0, 0.01, "suffix:km") var altitude := 0.0:
	set(value):
		altitude = value
		emit_changed()
## How bright the sun makes it, outside the air. The sun light's colour and energy do not count: they
## are what reaches the ground, and the air takes its share here (a SkyDayCycle sets the light so).
@export_range(0.0, 100.0, 0.1, "or_greater") var sun_intensity := 10.0:
	set(value):
		sun_intensity = value
		emit_changed()
## How bright the moon's light makes it (its light's energy times this).
@export_range(0.0, 100.0, 0.1, "or_greater") var moon_intensity := 4.0:
	set(value):
		moon_intensity = value
		emit_changed()
## How much brighter the sky stays as the sun goes down, as eyes adapt to the dusk: 0 as dark as
## the light through the air makes it (use 0 when the game's exposure adapts already). The volumetric
## clouds brighten with it (a SkyComposer shares it: skykit_sun_space.w; without one, 0).
@export_range(0.0, 1.0, 0.01) var adapt := 0.6:
	set(value):
		adapt = value
		emit_changed()
## The colour it keeps at night, so a night stays readable (blue, not black).
@export var night := Color(0.06, 0.09, 0.2):
	set(value):
		night = value
		emit_changed()
## Below the horizon.
@export var ground := Color(0.36, 0.34, 0.31):
	set(value):
		ground = value
		emit_changed()
## How much of the ground's colour shows below the horizon: 0 the horizon's all the way down.
@export_range(0.0, 1.0, 0.01) var ground_amount := 0.0:
	set(value):
		ground_amount = value
		emit_changed()
## Multiplies all of it.
@export_range(0.0, 16.0, 0.01, "or_greater") var energy := 1.0:
	set(value):
		energy = value
		emit_changed()
## Samples along each pixel's view: more is smoother at the horizon and costs more.
@export_range(4, 32, 1) var steps := 12:
	set(value):
		steps = value
		emit_changed()


func _sky_kind() -> Kind:
	return Kind.BACKGROUND


func _sky_include() -> String:
	return "res://addons/sky_kit/shaders/layers/sky_atmosphere.gdshaderinc"


func _sky_uniforms() -> PackedStringArray:
	return PackedStringArray(
		[
			"air_tint",
			"air_density",
			"haze_tint",
			"haze_density",
			"haze_height",
			"haze_forward",
			"ozone",
			"multiple",
			"altitude",
			"sun_intensity",
			"moon_intensity",
			"night",
			"ground",
			"ground_amount",
			"energy",
			"steps",
		]
	)


func _sky_code(p: String) -> String:
	var args := PackedStringArray(
		[
			"skykit_rgb({p}air_tint.rgb)",
			"{p}air_density",
			"skykit_rgb({p}haze_tint.rgb)",
			"{p}haze_density",
			"{p}haze_height",
			"{p}haze_forward",
			"{p}ozone",
			"{p}multiple",
			"{p}altitude",
			"{p}sun_intensity",
			"{p}moon_intensity",
			"skykit_rgb({p}night.rgb)",
			"skykit_rgb({p}ground.rgb)",
			"{p}ground_amount",
			"{p}energy",
			"{p}steps",
		]
	)
	return ("skykit_atmosphere_draw(sk, %s);" % ", ".join(args)).format({"p": p})


func _sky_in_radiance() -> bool:
	return true


## The sky's light for the clouds, from the same air as its shader (core/sky_air.gd).
func _sky_light(sun: Vector3, moon: Vector3, moon_light: Color) -> Dictionary:
	var rayleigh := SkyAir.RAYLEIGH * _linear(air_tint) * air_density
	var mie := SkyAir.MIE * _linear(haze_tint) * haze_density
	var ozone_km := SkyAir.OZONE * ozone
	var air := [rayleigh, mie, ozone_km]
	var adapted := 1.0
	if adapt > 0.0 and sun.y > -0.35 and sun.y < 0.35:
		var noon := _luma(_scatter(Vector3.UP, Vector3.UP, air, 4, 2))
		var now := _luma(_scatter(Vector3.UP, sun, air, 4, 2))
		adapted = clampf(pow(noon / maxf(now, noon * 1e-4), adapt), 1.0, 40.0)
	# Around the horizon (toward the sun, away, and both sides) and over the sky (up, and the same four
	# higher).
	var along := Vector3(sun.x, 0.0, sun.z)
	along = along.normalized() if along.length_squared() > 1e-6 else Vector3.FORWARD
	var across := Vector3(-along.z, 0.0, along.x)
	var horizon := Vector3.ZERO
	var above := _sky_toward(Vector3.UP, sun, moon, moon_light, air, adapted)
	for side: Vector3 in [along, -along, across, -across]:
		horizon += _sky_toward((side + Vector3.UP * 0.05).normalized(), sun, moon, moon_light, air, adapted)
		above += _sky_toward((side + Vector3.UP * 0.7).normalized(), sun, moon, moon_light, air, adapted)
	horizon /= 4.0
	above /= 5.0
	return {
		"horizon": Color(horizon.x, horizon.y, horizon.z),
		"above": Color(above.x, above.y, above.z),
		"adapt": adapted,
	}


# What the sky draws toward `dir`, as its shader does (fewer steps).
func _sky_toward(dir: Vector3, sun: Vector3, moon: Vector3, moon_light: Color, air: Array, adapted: float) -> Vector3:
	var light := Vector3.ZERO
	if sun.y > -0.35:
		light += sun_intensity * adapted * _scatter(dir, sun, air, 6, 3)
	if moon_intensity > 0.0 and moon.y > -0.2 and moon_light.get_luminance() > 0.0:
		light += _linear(moon_light, false) * moon_intensity * _scatter(dir, moon, air, 3, 2)
	light += _linear(night) * smoothstep(-0.02, -0.2, sun.y)
	return light * energy


func _scatter(dir: Vector3, light_dir: Vector3, air: Array, steps: int, light_steps: int) -> Vector3:
	return SkyAir.scatter(
		dir, light_dir, altitude, air[0], air[1], air[2], haze_height, haze_forward, multiple, steps, light_steps
	)


static func _linear(color: Color, decode := true) -> Vector3:
	var c := color.srgb_to_linear() if decode else color
	return Vector3(c.r, c.g, c.b)


static func _luma(v: Vector3) -> float:
	return v.x * 0.2126 + v.y * 0.7152 + v.z * 0.0722
