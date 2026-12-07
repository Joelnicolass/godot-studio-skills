@tool
class_name SkyGlobals
extends RefCounted

## The global shader uniforms SkyKit writes, so any shader can read them (shaders/sky_common.gdshaderinc
## declares them): the time, the sun and the moon, and the day's palette. Everything that moves goes
## here and not in the sky's material: a global that changes redraws the sky but does not re-render
## its reflections (a uniform of the material does), so the sky moves every frame and the reflections
## follow at the pace a SkyComposer sets. Colours are linear, the same in every renderer.
##
## One writer each: a SkyComposer writes the time, the sun, the moon, the wind, the clouds' evolution,
## the cloud deck and the air; a SkyDayCycle writes the day and its palette; a SkyWeather the weather
## and the lightning; a SkyCloudShadows the shadows; a SkyCloudBuffer its clouds (declared in
## sky_cloud_buffer.gdshaderinc).
## The plugin declares them in Project Settings > Shader Globals when it is enabled (and adds any a
## newer SkyKit brings, each time the editor starts), so a baked sky compiles from the start; without
## the plugin a composer declares them before its sky compiles.

## Name: [type, default].
const ALL := {
	# Seconds, advanced by the composer.
	&"skykit_time": [RenderingServer.GLOBAL_VAR_TYPE_FLOAT, 0.0],
	# xyz: where the sky is seen from, metres (the composer's camera).
	&"skykit_camera": [RenderingServer.GLOBAL_VAR_TYPE_VEC4, Vector4(0.0, 0.0, 0.0, 0.0)],
	# xyz: toward the sun. w: its light's energy (0: no sun).
	&"skykit_sun": [RenderingServer.GLOBAL_VAR_TYPE_VEC4, Vector4(0.0, 0.574, -0.819, 1.0)],
	# rgb: the sun's light colour, linear. w: its light's angular size in radians (0: none set).
	&"skykit_sun_color": [RenderingServer.GLOBAL_VAR_TYPE_VEC4, Vector4(1.0, 0.9, 0.75, 0.0)],
	# xyz: toward the moon. w: its light's energy.
	&"skykit_moon": [RenderingServer.GLOBAL_VAR_TYPE_VEC4, Vector4(0.0, -0.574, 0.819, 0.0)],
	# rgb: the moon's light colour, linear. w: its light's angular size in radians.
	&"skykit_moon_color": [RenderingServer.GLOBAL_VAR_TYPE_VEC4, Vector4(0.55, 0.65, 1.0, 0.0)],
	# x: the hour (0 to 24). y: the moon's phase (0 new, 0.5 full). z, w: unused.
	&"skykit_day": [RenderingServer.GLOBAL_VAR_TYPE_VEC4, Vector4(12.0, 0.5, 0.0, 0.0)],
	# xyz: the sky's pole, the axis the stars turn around. w: how far they turned (radians).
	&"skykit_pole": [RenderingServer.GLOBAL_VAR_TYPE_VEC4, Vector4(0.0, 0.574, -0.819, 0.0)],
	# The day palette's sky colours, linear; a for the glow is its strength.
	&"skykit_day_top": [RenderingServer.GLOBAL_VAR_TYPE_VEC4, Vector4(0.047, 0.171, 0.571, 1.0)],
	&"skykit_day_horizon": [RenderingServer.GLOBAL_VAR_TYPE_VEC4, Vector4(0.479, 0.651, 0.831, 1.0)],
	&"skykit_day_ground": [RenderingServer.GLOBAL_VAR_TYPE_VEC4, Vector4(0.479, 0.651, 0.831, 1.0)],
	&"skykit_day_glow": [RenderingServer.GLOBAL_VAR_TYPE_VEC4, Vector4(1.0, 0.522, 0.214, 0.0)],
	# xy: how far the wind carried the clouds, metres along X and Z. zw: the wind, m/s.
	&"skykit_wind": [RenderingServer.GLOBAL_VAR_TYPE_VEC4, Vector4(0.0, 0.0, 12.0, 4.0)],
	# How far the clouds have changed shape: the composer's cloud_evolution times its seconds.
	&"skykit_evolution": [RenderingServer.GLOBAL_VAR_TYPE_FLOAT, 0.0],
	# The cloud deck that casts shadows: height m (0: none), cloud size m, cover (negative, -1 - the
	# cover: moved by the weather), softness.
	&"skykit_deck": [RenderingServer.GLOBAL_VAR_TYPE_VEC4, Vector4(0.0, 0.0, 0.0, 0.0)],
	# x: how fast the deck drifts with the wind. y: its pattern. z: how stretched along the wind. w: how
	# much its cover changes from place to place.
	&"skykit_deck_shape": [RenderingServer.GLOBAL_VAR_TYPE_VEC4, Vector4(1.0, 0.0, 1.0, 0.0)],
	# rgb: the air's colour toward the horizon, linear. w: the fog's density per metre (0: none).
	&"skykit_air": [RenderingServer.GLOBAL_VAR_TYPE_VEC4, Vector4(0.78, 0.86, 1.0, 0.0)],
	# rgb: the sky's light from above, linear. w: unused.
	&"skykit_air_light": [RenderingServer.GLOBAL_VAR_TYPE_VEC4, Vector4(0.33, 0.45, 0.68, 0.0)],
	# rgb: the sun's light before the air, linear. w: how much the sky brightens at dusk (1: none).
	&"skykit_sun_space": [RenderingServer.GLOBAL_VAR_TYPE_VEC4, Vector4(1.0, 1.0, 1.0, 1.0)],
	# The cloud cover map (a path: its texture).
	&"skykit_cover_map": [RenderingServer.GLOBAL_VAR_TYPE_SAMPLER2D, "res://addons/sky_kit/textures/cloud_cover.png"],
	# Blue noise (a path: its texture), where each pixel's march starts.
	&"skykit_blue_noise": [RenderingServer.GLOBAL_VAR_TYPE_SAMPLER2D, "res://addons/sky_kit/textures/blue_noise.png"],
	# x: the cloud cover 0 to 1 (0.5: every deck as set). y: the storm 0 to 1.
	&"skykit_weather": [RenderingServer.GLOBAL_VAR_TYPE_VEC4, Vector4(0.5, 0.0, 0.0, 0.0)],
	# xyz: toward the last lightning, its length 1 + its distance in km. w: how bright its flash is now.
	&"skykit_flash": [RenderingServer.GLOBAL_VAR_TYPE_VEC4, Vector4(0.0, 1.0, 0.0, 0.0)],
	# x: how dark the cloud shadows are. y: their reach in m (0: no limit). z: 1 while the pass draws.
	&"skykit_shadows": [RenderingServer.GLOBAL_VAR_TYPE_VEC4, Vector4(0.6, 0.0, 0.0, 0.0)],
	# A SkyCloudBuffer's clouds (a path: what it holds when there is none, nothing).
	&"skykit_cloud_buffer": [RenderingServer.GLOBAL_VAR_TYPE_SAMPLER2D, "res://addons/sky_kit/textures/no_clouds.png"],
	# The view the buffer holds: its camera's projection times its rotation.
	&"skykit_cloud_buffer_view": [RenderingServer.GLOBAL_VAR_TYPE_MAT4, Projection.IDENTITY],
	# xyz: where the buffer's camera was. w: 1 while it holds clouds.
	&"skykit_cloud_buffer_at": [RenderingServer.GLOBAL_VAR_TYPE_VEC4, Vector4(0.0, 0.0, 0.0, 0.0)],
}
## The type names Project Settings uses.
const TYPE_NAMES := {
	RenderingServer.GLOBAL_VAR_TYPE_VEC4: "vec4",
	RenderingServer.GLOBAL_VAR_TYPE_FLOAT: "float",
	RenderingServer.GLOBAL_VAR_TYPE_SAMPLER2D: "sampler2D",
	RenderingServer.GLOBAL_VAR_TYPE_MAT4: "mat4",
}

static var _declared := false
static var _last := {}


## Declares, in this process, the ones Project Settings does not: before any shader that reads
## them compiles. Once.
static func declare() -> void:
	if _declared:
		return
	_declared = true
	for name: StringName in ALL:
		if ProjectSettings.has_setting("shader_globals/" + name):
			continue
		var entry: Array = ALL[name]
		var value: Variant = entry[1]
		if entry[0] == RenderingServer.GLOBAL_VAR_TYPE_SAMPLER2D:
			value = load(value)
		RenderingServer.global_shader_parameter_add(name, entry[0], value)


## Writes the missing ones into Project Settings, leaving every other shader global as it is (the
## plugin, when enabled). True if any was new.
static func add_to_project() -> bool:
	var added := false
	for name: StringName in ALL:
		var key := "shader_globals/" + name
		if ProjectSettings.has_setting(key):
			continue
		var entry: Array = ALL[name]
		ProjectSettings.set_setting(key, {"type": TYPE_NAMES[entry[0]], "value": entry[1]})
		added = true
	return added


## A colour as the globals take it: linear, in a Vector4 (a: `alpha`).
static func linear(color: Color, alpha := 1.0) -> Vector4:
	var c := color.srgb_to_linear()
	return Vector4(c.r, c.g, c.b, alpha)


## Sets one, unless `written` (the writer's own record) says it has that value already: setting a
## global costs a little even when it does not change. True if it was set.
static func write(name: StringName, value: Variant, written: Dictionary) -> bool:
	if written.has(name) and written[name] == value:
		return false
	written[name] = value
	_last[name] = value
	RenderingServer.global_shader_parameter_set(name, value)
	return true


## What SkyKit last wrote to one (its default if nothing has): the sun's direction, the day's
## colours, for a game's own code. Reading it back from the RenderingServer would wait for the
## renderer.
static func value(name: StringName) -> Variant:
	if _last.has(name):
		return _last[name]
	return (ALL[name] as Array)[1] if ALL.has(name) else null
