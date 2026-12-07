@tool
@icon("res://addons/sky_kit/icons/sky_gradient.svg")
class_name SkyGradient
extends SkyLayer
## A background: the sky's colour by height, from the horizon to the top, with an optional middle
## band, the ground below and a glow toward the sun. Toon, painted, pixel and stylized skies start
## here. Its colours are its own, or the day palette's (a SkyDayCycle writes them as the hours go).

## Where its colours come from.
enum Colors {
	OWN,  ## The colours below.
	DAY,  ## The day palette's: a SkyDayCycle writes them (top, horizon, ground and the glow).
}

## Where its colours come from: its own or the day palette's.
@export var colors_from := Colors.OWN:
	set(value):
		colors_from = value
		emit_changed()
## Overhead.
@export var top := Color(0.24, 0.45, 0.78):
	set(value):
		top = value
		emit_changed()
## At the horizon. Below it too, unless ground_amount says otherwise: give the depth fog this colour
## and the far ground melts into the sky.
@export var horizon := Color(0.72, 0.83, 0.92):
	set(value):
		horizon = value
		emit_changed()
## Below the horizon.
@export var ground := Color(0.42, 0.44, 0.45):
	set(value):
		ground = value
		emit_changed()
## The glow toward the sun, strongest low (a sunset's). Its alpha is how strong.
@export var glow := Color(1.0, 0.72, 0.45, 0.0):
	set(value):
		glow = value
		emit_changed()
## A band between the horizon and the top (a dawn's rose). With the day's colors it keeps its hue and
## takes the brightness of the sky around it, so it dims at night.
@export var middle := Color(0.85, 0.62, 0.65):
	set(value):
		middle = value
		emit_changed()
## How much of the middle band shows: 0 none.
@export_range(0.0, 1.0, 0.01) var middle_amount := 0.0:
	set(value):
		middle_amount = value
		emit_changed()
## How high the horizon's colour reaches: small, a thin line; 1, halfway; more, most of the sky.
@export_range(0.05, 4.0, 0.01) var horizon_size := 0.6:
	set(value):
		horizon_size = value
		emit_changed()
## How much of the ground's colour shows below the horizon: 0 the horizon's all the way down.
@export_range(0.0, 1.0, 0.01) var ground_amount := 0.0:
	set(value):
		ground_amount = value
		emit_changed()
## How fast the ground's colour takes over below the horizon: small, at once.
@export_range(0.01, 1.0, 0.01) var ground_size := 0.15:
	set(value):
		ground_size = value
		emit_changed()
## How wide the glow is: 0 tight around the sun, 1 half the sky.
@export_range(0.0, 1.0, 0.01) var glow_size := 0.35:
	set(value):
		glow_size = value
		emit_changed()
## Multiplies every colour (a darker night, a brighter noon).
@export_range(0.0, 16.0, 0.01, "or_greater") var energy := 1.0:
	set(value):
		energy = value
		emit_changed()


func _sky_kind() -> Kind:
	return Kind.BACKGROUND


func _sky_include() -> String:
	return "res://addons/sky_kit/shaders/layers/sky_gradient.gdshaderinc"


func _sky_uniforms() -> PackedStringArray:
	var out := PackedStringArray(
		["middle", "middle_amount", "horizon_size", "ground_amount", "ground_size", "glow_size", "energy"]
	)
	if colors_from == Colors.OWN:
		out.append_array(["top", "horizon", "ground", "glow"])
	return out


func _sky_code(p: String) -> String:
	var colors := PackedStringArray(
		[
			"skykit_day_top.rgb",
			"skykit_day_horizon.rgb",
			"skykit_day_ground.rgb",
			"skykit_day_glow.rgb * skykit_day_glow.a"
		]
	)
	var middle_color := "skykit_gradient_match(skykit_rgb({p}middle.rgb), skykit_day_top.rgb, skykit_day_horizon.rgb)"
	if colors_from == Colors.OWN:
		middle_color = "skykit_rgb({p}middle.rgb)"
		colors = PackedStringArray(
			[
				"skykit_rgb({p}top.rgb)",
				"skykit_rgb({p}horizon.rgb)",
				"skykit_rgb({p}ground.rgb)",
				"skykit_rgb({p}glow.rgb) * {p}glow.a",
			]
		)
	var args := PackedStringArray(
		[
			colors[0],
			middle_color,
			"{p}middle_amount",
			colors[1],
			colors[2],
			"{p}horizon_size",
			"{p}ground_amount",
			"{p}ground_size",
			colors[3],
			"{p}glow_size",
			"{p}energy",
		]
	)
	return ("skykit_gradient_draw(sk, %s);" % ", ".join(args)).format({"p": p})


func _sky_in_radiance() -> bool:
	return true


## The sky's light for the clouds: its own colours, or the day palette's.
func _sky_light(_sun: Vector3, _moon: Vector3, _moon_light: Color) -> Dictionary:
	var high := top.srgb_to_linear()
	var low := horizon.srgb_to_linear()
	if colors_from == Colors.DAY:
		var day_top: Vector4 = SkyGlobals.value(&"skykit_day_top")
		var day_horizon: Vector4 = SkyGlobals.value(&"skykit_day_horizon")
		high = Color(day_top.x, day_top.y, day_top.z)
		low = Color(day_horizon.x, day_horizon.y, day_horizon.z)
	return {"horizon": low * energy, "above": (high + low) * 0.5 * energy, "adapt": 1.0}
