@tool
@icon("res://addons/sky_kit/icons/sky_panorama.svg")
class_name SkyPanorama
extends SkyLayer
## A background: a picture of the whole sky (equirectangular: twice as wide as tall), turned, tinted
## and made brighter or darker; painted skies, photos, HDRIs. A flow map moves its clouds along
## the flow (red and green: the direction, 0.5 still). Its horizon row gives the horizon's colour.

## The panorama: an image twice as wide as tall, the top of the sky at the top.
@export var panorama: Texture2D:
	set(value):
		panorama = value
		emit_changed()
## An HDR panorama (.hdr, .exr): its colours are already linear light.
@export var hdr := false:
	set(value):
		hdr = value
		emit_changed()
## Multiplies its colours.
@export var tint := Color.WHITE:
	set(value):
		tint = value
		emit_changed()
## How bright it is.
@export_range(0.0, 16.0, 0.01, "or_greater") var energy := 1.0:
	set(value):
		energy = value
		emit_changed()
## Turns it around the up axis, in degrees.
@export_range(-180.0, 180.0, 0.1, "suffix:°") var rotation := 0.0:
	set(value):
		rotation = value
		emit_changed()
## Moves its clouds along a flow (red and green: the direction, 0.5 still), the same size as the
## panorama. Empty: still.
@export var flow: Texture2D:
	set(value):
		flow = value
		emit_changed()
## How fast the flow moves it.
@export_range(0.0, 1.0, 0.001) var flow_speed := 0.02:
	set(value):
		flow_speed = value
		emit_changed()
## How far along the flow a cycle goes, as a share of the panorama.
@export_range(0.0, 0.2, 0.001) var flow_strength := 0.02:
	set(value):
		flow_strength = value
		emit_changed()


func _sky_kind() -> Kind:
	return Kind.BACKGROUND


func _sky_uniforms() -> PackedStringArray:
	var out := PackedStringArray(["tint", "energy", "rotation"])
	if panorama != null:
		out.append("panorama")
	if panorama != null and flow != null:
		out.append_array(["flow", "flow_speed", "flow_strength"])
	return out


func _sky_texture_hint(property: String) -> String:
	if property == "flow":
		return "filter_linear, repeat_enable"
	if hdr:
		return "filter_linear_mipmap, repeat_enable"
	return "source_color, filter_linear_mipmap, repeat_enable"


func _sky_code(p: String) -> String:
	if panorama == null:
		return "sk.color = vec3(0.0);\nsk.horizon = vec3(0.0);"
	var decode := "%s" if hdr else "skykit_rgb(%s)"
	var lines := PackedStringArray()
	lines.append("vec2 uv = skykit_equirect(skykit_turn_y(sk.dir, radians({p}rotation)));")
	lines.append("vec4 grad = skykit_seam_grad(uv);")
	if flow != null:
		lines.append("vec2 drift = (texture({p}flow, uv).rg * 2.0 - 1.0) * {p}flow_strength;")
		lines.append("float cycle = sk.time * {p}flow_speed;")
		lines.append("vec3 first = textureGrad({p}panorama, uv + drift * fract(cycle), grad.xy, grad.zw).rgb;")
		lines.append("vec3 second = textureGrad({p}panorama, uv + drift * fract(cycle + 0.5), grad.xy, grad.zw).rgb;")
		lines.append("vec3 seen = mix(first, second, abs(1.0 - 2.0 * fract(cycle)));")
	else:
		lines.append("vec3 seen = textureGrad({p}panorama, uv, grad.xy, grad.zw).rgb;")
	lines.append("vec3 scale = skykit_rgb({p}tint.rgb) * {p}energy;")
	lines.append("sk.color = " + decode % "seen" + " * scale;")
	lines.append("sk.horizon = " + decode % "textureLod({p}panorama, vec2(uv.x, 0.5), 4.0).rgb" + " * scale;")
	return "\n".join(lines).format({"p": p})


func _sky_in_radiance() -> bool:
	return true
