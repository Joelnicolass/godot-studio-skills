@tool
@icon("res://addons/sky_kit/icons/sky_layer.svg")
class_name SkyLayer
extends Resource
## One piece of a composed sky: a background, a body, clouds, the horizon or an effect. A SkyRecipe
## stacks layers back to front and writes one sky shader from them; each layer brings its include
## (its functions), its uniforms (some of its properties) and the lines it adds to `sky()`.
##
## A new kind of layer extends this and overrides the `_sky_*` methods; its properties call
## [method emit_changed] when set. A value change reaches the sky at once; a change that alters the
## code (a switch that adds or removes lines) recompiles it.

## Where a layer goes in the stack, back to front. The recipe keeps the order it is given; the kind
## only names what a layer is (the composer warns of a background over other layers).
enum Kind {
	BACKGROUND,  ## The whole sky's colour: draws over everything before it.
	BODY,  ## The sun, the moon, stars, planets: added over the background.
	CLOUDS,  ## Clouds: cover what is behind them.
	HORIZON,  ## Hills and haze along the horizon: cover what is behind them, low.
	EFFECT,  ## Anything else, last.
}

## Off: the sky does not draw it, nor compile it.
@export var enabled := true:
	set(value):
		enabled = value
		emit_changed()

var _textures: Dictionary = {}


## What it is (Kind).
func _sky_kind() -> Kind:
	return Kind.BODY


## The include with this layer's functions (a res:// path), or "" for none.
func _sky_include() -> String:
	return ""


## The properties that become uniforms of the sky shader, by name. Their types give the uniforms'
## types: float, int, bool, Vector2/3/4, Color (vec4 source_color), Texture2D, Gradient and Curve
## (a sampler2D: a Gradient or a Curve is drawn into a texture). A range hint is kept.
func _sky_uniforms() -> PackedStringArray:
	return PackedStringArray()


## The lines this layer adds to `sky()`. `p` is its uniforms' prefix (the uniform of `size` is
## `<p>size`); `sk` is the SkyKit state (shaders/sky_common.gdshaderinc). Colours and textures read
## with source_color go through skykit_rgb() to be linear in every renderer.
func _sky_code(_p: String) -> String:
	return ""


## Whether the reflections' pass (the radiance cubemap) draws it too. Only smooth layers should: the
## reflections are blurred anyway, and a detailed layer there costs on every refresh.
func _sky_in_radiance() -> bool:
	return false


## Its lines in the reflections' pass when [method _sky_in_radiance] is false (or it draws in a
## lower-resolution pass): a cheaper version, so the light the sky sends the world sees it (an
## overcast darkens the ground). Empty: it is not in the reflections.
func _sky_radiance_code(_p: String) -> String:
	return ""


## The heights it stands between, in metres, if it is a deck of clouds (Vector2(bottom, top)), or
## ZERO. Decks next to each other in a recipe are drawn in the order a ray meets them (looking up
## the lowest in front, looking down the highest), whatever their order in the stack.
func _sky_slab() -> Vector2:
	return Vector2.ZERO


## Its lines in the full pass where its lower-resolution pass is laid ([method _sky_subpass]), after
## that pass's colour: what it draws there instead of in its pass (a deck reads a SkyCloudBuffer).
## Empty: nothing.
func _sky_lay_code(_p: String) -> String:
	return ""


## Whether it draws with this renderer: "forward_plus", "mobile" or "gl_compatibility".
func _sky_runs_on(_renderer: String) -> bool:
	return true


## What draws in its place where it does not run (null: nothing).
func _sky_fallback() -> SkyLayer:
	return null


## The cloud deck this layer casts, for the shadows on the ground and anything else that follows the
## clouds (sky_deck.gdshaderinc): [Vector4(height m, cloud size m, cover ([method deck_cover]),
## softness), Vector4(drift, pattern, stretch along the wind (1: round), cover variation)], or empty if
## it casts none. A SkyComposer writes the first one of its drawn layers to skykit_deck and skykit_deck_shape.
func _sky_deck() -> Array[Vector4]:
	return []


## A deck's cover as sky_deck.gdshaderinc takes it: `cover` (0 to 1) as it is, or, when it
## `follows_weather`, -1 - cover: the weather moves it (skykit_weather.x 0.5 leaves it as it is).
static func deck_cover(cover: float, follows_weather: bool) -> float:
	return -1.0 - cover if follows_weather else cover


## The light the sky this background draws sends, for the clouds (a SkyComposer asks the first
## background it draws, when the sun or the moon moves, and writes skykit_air, skykit_air_light and
## skykit_sun_space.w): {"horizon": the sky's colour toward the horizon, "above": its light on a
## surface facing up, "adapt": how much it brightens the sun's light at dusk (1: none)}, the colours
## linear as the sky draws them. Empty: the day palette's colours (skykit_day_*). `sun` and `moon`
## point toward them; `moon_light` is the moon light's colour times its energy, linear.
func _sky_light(_sun: Vector3, _moon: Vector3, _moon_light: Color) -> Dictionary:
	return {}


## The lower-resolution pass that draws it in Forward+: 0 none (it draws in the sky's own pass, at
## full resolution), 2 the half-resolution pass, 4 the quarter. A layer that asks for one gives that
## pass's lines in [method _sky_subpass_code]; in Mobile (whose pass keeps a 2-bit alpha) and
## Compatibility (which has none) its [method _sky_code] draws at full resolution.
func _sky_subpass() -> int:
	return 0


## Its lines in the lower-resolution pass: they lay its colour over `vec4 sub` (rgb: the light it
## adds, premultiplied; a: how much it covers), in front of what is there. Only `sk` is there, as
## skykit_begin() made it: the layers before it are not drawn in that pass. The recipe lays the pass
## over the sky where the first layer of that pass stands in the stack.
func _sky_subpass_code(_p: String) -> String:
	return ""


## The hint of a texture uniform, after the colon, when the default (a colour texture that repeats,
## with mipmaps) does not fit.
func _sky_texture_hint(_property: String) -> String:
	return "source_color, filter_linear_mipmap, repeat_enable"


## A short name for the generated code: the class name without "Sky", in snake case ("gradient").
func sky_name() -> String:
	var script := get_script() as Script
	var named := script.get_global_name() if script != null else &""
	var text := String(named)
	if text.is_empty():
		return "layer"
	if text.begins_with("Sky") and text.length() > 3:
		text = text.substr(3)
	return text.to_snake_case()


## The uniform declaration of one of its properties: `uniform <type> <p><name> : <hint>;`.
func uniform_line(property: String, p: String) -> String:
	var info := _property_info(property)
	if info.is_empty():
		push_error("SkyKit: %s has no property %s" % [sky_name(), property])
		return ""
	var type := ""
	var hint := ""
	match int(info["type"]):
		TYPE_FLOAT:
			type = "float"
			hint = _range_hint(info)
		TYPE_INT:
			type = "int"
			hint = _range_hint(info) if int(info["hint"]) == PROPERTY_HINT_RANGE else ""
		TYPE_BOOL:
			type = "bool"
		TYPE_VECTOR2:
			type = "vec2"
		TYPE_VECTOR3:
			type = "vec3"
		TYPE_VECTOR4:
			type = "vec4"
		TYPE_COLOR:
			type = "vec4"
			hint = "source_color"
		TYPE_OBJECT:
			var kind := String(info["hint_string"])
			type = "sampler2D"
			if kind == "Gradient":
				hint = "source_color, filter_linear, repeat_disable"
			elif kind == "Curve":
				hint = "filter_linear, repeat_disable"
			else:
				hint = _sky_texture_hint(property)
		_:
			push_error("SkyKit: %s.%s is not a type a uniform takes" % [sky_name(), property])
			return ""
	var line := "uniform %s %s%s" % [type, p, property]
	if not hint.is_empty():
		line += " : " + hint
	return line + ";"


## The value the material gets for one of its uniforms: the property, or the texture drawn from a
## Gradient or a Curve.
func uniform_value(property: String) -> Variant:
	var value: Variant = get(property)
	if value is Gradient:
		var texture := _textures.get(property) as GradientTexture1D
		if texture == null:
			texture = GradientTexture1D.new()
			texture.width = 256
			_textures[property] = texture
		if texture.gradient != value:
			texture.gradient = value
		return texture
	if value is Curve:
		var texture := _textures.get(property) as CurveTexture
		if texture == null:
			texture = CurveTexture.new()
			texture.width = 256
			_textures[property] = texture
		if texture.curve != value:
			texture.curve = value
		return texture
	return value


## For a setter of a sub-resource (a Gradient, a Curve, a texture): its own changes reach the sky.
func _watch(before: Resource, after: Resource) -> void:
	if before != null and before.changed.is_connected(emit_changed):
		before.changed.disconnect(emit_changed)
	if after != null and not after.changed.is_connected(emit_changed):
		after.changed.connect(emit_changed)


func _property_info(property: String) -> Dictionary:
	for info in get_property_list():
		if info["name"] == property:
			return info
	return {}


func _range_hint(info: Dictionary) -> String:
	if int(info["hint"]) != PROPERTY_HINT_RANGE:
		return ""
	var parts := String(info["hint_string"]).split(",")
	if parts.size() < 2 or not parts[0].strip_edges().is_valid_float() or not parts[1].strip_edges().is_valid_float():
		return ""
	var low := parts[0].strip_edges()
	var high := parts[1].strip_edges()
	if int(info["type"]) == TYPE_FLOAT:
		low = _float_text(low)
		high = _float_text(high)
	elif int(info["type"]) == TYPE_INT:
		low = str(roundi(low.to_float()))
		high = str(roundi(high.to_float()))
	return "hint_range(%s, %s)" % [low, high]


func _float_text(text: String) -> String:
	return text if "." in text or "e" in text else text + ".0"
