@tool
@icon("res://addons/sky_kit/icons/sky_space.svg")
class_name SkySpace
extends SkyLayer
## A body: what lies behind the stars. Nebulae in two colours, the band of a galaxy across the sky
## with dark dust in it, and a star map (a panorama of the night sky) added on top. They turn with
## the stars and show at night; day_visibility 1 and below_horizon make a sky in space.

## The nebulae's first colour.
@export var nebula_color := Color(0.35, 0.18, 0.55):
	set(value):
		nebula_color = value
		emit_changed()
## Their second colour.
@export var nebula_color_2 := Color(0.12, 0.35, 0.6):
	set(value):
		nebula_color_2 = value
		emit_changed()
## How much nebula: 0 none.
@export_range(0.0, 4.0, 0.01, "or_greater") var nebula_amount := 0.25:
	set(value):
		nebula_amount = value
		emit_changed()
## How big the nebulae are: small is big.
@export_range(0.2, 12.0, 0.01) var nebula_scale := 2.0:
	set(value):
		nebula_scale = value
		emit_changed()
## The galaxy band's colour.
@export var band_color := Color(0.85, 0.82, 0.95):
	set(value):
		band_color = value
		emit_changed()
## How bright the band is: 0 none.
@export_range(0.0, 4.0, 0.01, "or_greater") var band_amount := 0.12:
	set(value):
		band_amount = value
		emit_changed()
## Which way the band crosses the sky, in degrees.
@export_range(-180.0, 180.0, 0.1, "suffix:°") var band_angle := 35.0:
	set(value):
		band_angle = value
		emit_changed()
## How wide the band is.
@export_range(0.02, 1.0, 0.01) var band_width := 0.18:
	set(value):
		band_width = value
		emit_changed()
## A panorama of the night sky (equirectangular), added. Empty: none.
@export var map: Texture2D:
	set(value):
		map = value
		emit_changed()
## How bright the map is.
@export_range(0.0, 16.0, 0.01, "or_greater") var map_energy := 1.0:
	set(value):
		map_energy = value
		emit_changed()
## How much it turns with the sky: 1 as the sky turns, 0 still.
@export_range(0.0, 1.0, 0.01) var turn := 1.0:
	set(value):
		turn = value
		emit_changed()
## How much it shows while the sun is up: 1 always (space).
@export_range(0.0, 1.0, 0.01) var day_visibility := 0.0:
	set(value):
		day_visibility = value
		emit_changed()
## Shown below the horizon too (space).
@export var below_horizon := false:
	set(value):
		below_horizon = value
		emit_changed()
## Octaves of the noise: more is finer and costs more.
@export_range(1, 6, 1) var detail := 4:
	set(value):
		detail = value
		emit_changed()
## Another sky for each number.
@export var pattern := 0:
	set(value):
		pattern = value
		emit_changed()


func _sky_include() -> String:
	return "res://addons/sky_kit/shaders/layers/sky_space.gdshaderinc"


func _sky_uniforms() -> PackedStringArray:
	var out := PackedStringArray(
		[
			"nebula_color",
			"nebula_color_2",
			"nebula_amount",
			"nebula_scale",
			"band_color",
			"band_amount",
			"band_angle",
			"band_width",
			"turn",
			"day_visibility",
			"below_horizon",
			"detail",
			"pattern",
		]
	)
	if map != null:
		out.append_array(["map", "map_energy"])
	return out


func _sky_texture_hint(_property: String) -> String:
	return "source_color, filter_linear_mipmap, repeat_enable"


func _sky_code(p: String) -> String:
	var lines := PackedStringArray()
	var map_light := "vec3(0.0)"
	if map != null:
		lines.append("vec2 map_uv = skykit_equirect(skykit_star_dir(sk, {p}turn));")
		lines.append("vec4 map_grad = skykit_seam_grad(map_uv);")
		lines.append("vec3 map_seen = textureGrad({p}map, map_uv, map_grad.xy, map_grad.zw).rgb;")
		lines.append("vec3 map_light = skykit_rgb(map_seen) * {p}map_energy;")
		map_light = "map_light"
	var args := PackedStringArray(
		[
			"skykit_rgb({p}nebula_color.rgb)",
			"skykit_rgb({p}nebula_color_2.rgb)",
			"{p}nebula_amount",
			"{p}nebula_scale",
			"skykit_rgb({p}band_color.rgb)",
			"{p}band_amount",
			"{p}band_angle",
			"{p}band_width",
			map_light,
			"{p}turn",
			"{p}day_visibility",
			"{p}below_horizon",
			"{p}detail",
			"float({p}pattern) * 7.31",
		]
	)
	lines.append("skykit_space_draw(sk, %s);" % ", ".join(args))
	return "\n".join(lines).format({"p": p})
