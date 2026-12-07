@tool
@icon("res://addons/sky_kit/icons/sky_day_cycle.svg")
class_name SkyDayCycle
extends Node
## Turns the day: moves the sun and moon lights with the hour and gives them their colour and
## energy, and the Environment its ambient light, fog colour and exposure, from a [SkyPalette]. The
## sky gets the hour, the moon's phase, the turn of the stars and the palette's sky colours as
## global shader uniforms (SkyGlobals). A SkyComposer's sky follows the lights by itself; any other
## sky works too (Godot's procedural or physical one, a panorama): the lights and the Environment
## change all the same.
##
## Its [member clock] (the core) keeps the hour and the days and knows where the sun, the moon and
## the stars are for a latitude and a season. The hour moves while the game runs, never in the
## editor: drag [member hour] there to see any time of day.
##
## It owns what it writes: the rotation, colour, energy and visibility of its lights (each one is
## hidden while it gives no light, so it costs nothing), and the Environment values its palette has,
## set on the RenderingServer side (the resource is not touched: they come back when this node
## leaves the tree).
##
## Give it a [member weather] and the sky's cover dims its lights and greys them, and a storm
## thickens the fog. The sky itself is lit by the lights as they were before the weather (a
## SkyComposer reads them with [method clear_color] and [method clear_energy]), so the clouds above
## keep their light. The weather's dimming goes with this node: a light it no longer turns (another
## sun, the node out of the tree) gets its clear colour and energy back.

## The sun came over the horizon.
signal sunrise
## The sun went under the horizon.
signal sunset
## A new day started (the hour went past 24:00): `day` is the clock's day.
signal new_day(day: int)

## The palette a day cycle with none uses (a copy of its own).
const DEFAULT_PALETTE := preload("res://addons/sky_kit/palettes/earth.tres")
## The group every SkyDayCycle in the tree is in (a SkyComposer finds its lights through it).
const GROUP := &"sky_kit_day_cycles"
# Warns about one of the kit's own files used as it is in a game's scene.
const KIT_FILES := preload("res://addons/sky_kit/core/sky_kit_files.gd")
## Below this energy a light is hidden.
const DARK := 0.0005

## The colours and strengths of the day, by the hour. Empty: a copy of palettes/earth.tres of its own. A palette is a
## resource: day cycles that share one share its changes.
@export var palette: SkyPalette:
	set(value):
		if palette != null and palette.changed.is_connected(_on_palette_changed):
			palette.changed.disconnect(_on_palette_changed)
		palette = value
		if palette != null:
			palette.changed.connect(_on_palette_changed)
		_on_palette_changed()
## The hour, from 0 up to 24: the sun is highest at 12:00. Set it to jump.
@export_range(0.0, 24.0, 0.01, "suffix:h") var hour := 12.0:
	get:
		return clock.hour
	set(value):
		clock.hour = value
		_dirty = true
## The hour moves while the game runs (never in the editor).
@export var running := true
## How long a whole day lasts in the game, in seconds.
@export_range(1.0, 3600.0, 1.0, "or_greater", "suffix:s") var day_length := 600.0:
	get:
		return clock.day_length
	set(value):
		clock.day_length = value
## The sun's light: this node turns it, colours it and hides it at night. Empty: the first
## DirectionalLight3D of the scene that shows in the sky, other than the moon's. A SkyComposer with
## no sun of its own follows this one.
@export var sun: DirectionalLight3D:
	set(value):
		sun = value
		_dirty = true
		update_configuration_warnings()
## The moon's light: turned to where the moon is, as bright as its phase, hidden by day. A SkyComposer
## with no moon of its own draws the moon where it is. Empty: no moon light (a SkyComposer then puts
## the sky's moon opposite the sun).
@export var moon: DirectionalLight3D:
	set(value):
		moon = value
		_found_sun = null
		_dirty = true
		update_configuration_warnings()
## The WorldEnvironment whose light and fog the palette sets. Empty: the environment the world uses.
@export var world_environment: WorldEnvironment:
	set(value):
		world_environment = value
		update_configuration_warnings()

@export_group("Light")
## The sun light's energy at its strongest, times the palette's sun_energy (or the air's).
@export_range(0.0, 16.0, 0.01, "or_greater") var sun_energy := 1.0:
	set(value):
		sun_energy = value
		_dirty = true
## The moon light's energy when the moon is full, times the palette's moon_energy.
@export_range(0.0, 4.0, 0.001, "or_greater") var moon_energy := 0.15:
	set(value):
		moon_energy = value
		_dirty = true
## Turns the lights in steps of this many degrees instead of smoothly: a light that moves all the
## time makes the shadows crawl, a stepped one redraws them now and then. The sky's sun and moon
## step with their lights. 0: smooth.
@export_range(0.0, 5.0, 0.01, "suffix:°") var light_step := 0.0:
	set(value):
		light_step = value
		_dirty = true

@export_group("Place")
## The place's latitude, in degrees: 0 the equator (the sun goes straight over), 90 the north pole,
## negative south (the sun goes through the north).
@export_range(-90.0, 90.0, 0.1, "suffix:°") var latitude := 35.0:
	get:
		return clock.latitude
	set(value):
		clock.latitude = value
		_dirty = true
## How far north of the equator the sun is these days, in degrees: 0 an equinox, 23.44 the northern
## summer (long days, a high sun), -23.44 its winter.
@export_range(-23.44, 23.44, 0.01, "or_greater", "or_less", "suffix:°") var season := 0.0:
	get:
		return clock.season
	set(value):
		clock.season = value
		_dirty = true
## Where north is, in degrees from -Z toward +X: turns the whole sky over the world.
@export_range(-180.0, 180.0, 0.1, "suffix:°") var north := 0.0:
	get:
		return clock.north
	set(value):
		clock.north = value
		_dirty = true

@export_group("Moon")
## The moon's phase at noon on day 0: 0 new, 0.25 the first quarter, 0.5 full.
@export_range(0.0, 1.0, 0.01) var moon_start := 0.5:
	get:
		return clock.moon_start
	set(value):
		clock.moon_start = value
		_dirty = true
## Days from one new moon to the next.
@export_range(1.0, 100.0, 0.01, "or_greater") var month_days := SkyClock.LUNAR_DAYS:
	get:
		return clock.month_days
	set(value):
		clock.month_days = value
		_dirty = true

@export_group("Weather")
## The SkyWeather whose cover dims the lights and whose storm thickens the fog. Empty (or out of the
## tree): the weather changes nothing here.
@export var weather: SkyWeather:
	set(value):
		weather = value
		_dirty = true
## The share of the lights' energy left under a covered sky (the weather's cover at 1). A cover of
## 0.5 or less leaves them as the palette says; between, it goes from one to the other.
@export_range(0.0, 1.0, 0.01) var overcast_light := 0.15:
	set(value):
		overcast_light = value
		_dirty = true
## The colour the lights turn toward as the cover closes, as far as they dim. The moon only with
## the palette's moon_color: with none, it keeps its own colour and only dims.
@export var overcast_color := Color(0.8, 0.84, 0.9):
	set(value):
		overcast_color = value
		_dirty = true
## The fog in a full storm, times the Environment's own density and height density (it grows with
## the storm; depth fog stops at 1, its strongest). Volumetric fog is left alone. 1: the storm leaves
## the fog alone.
@export_range(1.0, 10.0, 0.01, "or_greater") var storm_fog := 1.0

## The clock (the core): the hour, the days, and where the sun, the moon and the stars are.
var clock: SkyClock:
	get:
		if _clock == null:
			_clock = SkyClock.new()
		return _clock
## Whole days since the start (save it with the hour).
var day: int:
	get:
		return clock.day
	set(value):
		clock.day = value
		_dirty = true

var _clock: SkyClock
var _dirty := true
var _written := {}
var _env: Environment
var _env_wrote := {}
var _found_sun: DirectionalLight3D
# A light came into the tree: the sun may be another one.
var _look_again := true
var _looked := -1000
var _own_palette: SkyPalette
var _was_day := false
var _counted := false
# Each light's colour and energy before the weather: {light: [Color, float]}.
var _clear := {}
var _overcast_was := 0.0
var _caught_frame := -1


func _enter_tree() -> void:
	SkyGlobals.declare()
	add_to_group(GROUP)
	# What it wrote before it left may have been written over since.
	_written.clear()
	_look_again = true
	if not get_tree().node_added.is_connected(_on_node_added):
		get_tree().node_added.connect(_on_node_added)
	if palette == null:
		_on_palette_changed()
	_dirty = true
	_counted = false


func _exit_tree() -> void:
	if get_tree().node_added.is_connected(_on_node_added):
		get_tree().node_added.disconnect(_on_node_added)
	_give_back()
	_let_go(_clear)
	_clear.clear()


func _process(delta: float) -> void:
	if running and not Engine.is_editor_hint():
		var before := clock.day
		clock.advance(delta)
		_dirty = true
		if clock.day != before:
			new_day.emit(clock.day)
	_follow_weather()
	if _dirty:
		_apply()
	_write_environment()


## Sets the clock from the seconds since a shared start that began at `start_hour` on day 0: every
## machine that gives it the same seconds sees the same sky (send the seconds, not the hour).
func sync(seconds: float, start_hour := 12.0) -> void:
	clock.set_elapsed(seconds, start_hour)
	_dirty = true


## True while the sun is over the horizon.
func is_day() -> bool:
	return clock.is_day()


## How far the weather's cover shuts the light out: 0 with no [member weather] (or one out of the
## tree) or a cover of 0.5 or less, 1 at a cover of 1.
func overcast() -> float:
	if weather == null or not weather.is_inside_tree():
		return 0.0
	return SkyForecast.overcast(weather.cover)


## The fog's density the Environment gets now: its own, times up to [member storm_fog] in a storm
## (with depth fog, 1 at most). 0 with no Environment.
func fog_density() -> float:
	var env := environment()
	if env == null:
		return 0.0
	var thicker := _storm_thickens()
	if thicker == 1.0:
		return env.fog_density
	var density := env.fog_density * thicker
	return minf(density, maxf(env.fog_density, 1.0)) if env.fog_mode == Environment.FOG_MODE_DEPTH else density


## True for the sun and the moon lights this node turns. Asked before this node's turn in a frame (a
## SkyComposer earlier in the tree), it brings its lights up to date first.
func turns(light: Node) -> bool:
	_catch_up()
	return light != null and _clear.has(light)


## A light's colour before the weather greys it: what the sky is lit by. A light it does not turn:
## its own colour (null: black).
func clear_color(light: DirectionalLight3D) -> Color:
	if light == null:
		return Color.BLACK
	return (_clear[light][0] as Color) if turns(light) else light.light_color


## A light's energy before the weather dims it (0 under the horizon). A light it does not turn: its
## own energy (null: 0).
func clear_energy(light: DirectionalLight3D) -> float:
	if light == null:
		return 0.0
	return (_clear[light][1] as float) if turns(light) else light.light_energy


## The palette used: [member palette], or a copy of palettes/earth.tres of its own.
func drawn_palette() -> SkyPalette:
	if palette != null:
		return palette
	if _own_palette == null:
		_own_palette = DEFAULT_PALETTE.duplicate(true)
		_own_palette.changed.connect(_on_palette_changed)
	return _own_palette


## The light this node turns as the sun: [member sun], or the first DirectionalLight3D of the scene
## that shows in the sky, or null (also while [member sun] is out of the tree).
func sun_light() -> DirectionalLight3D:
	if sun != null:
		return sun if sun.is_inside_tree() else null
	if not is_inside_tree():
		return null
	var found := is_instance_valid(_found_sun) and _found_sun.is_inside_tree()
	# With none it looks again when a light comes into the tree (in the editor also every half second:
	# a light's Sky Mode may change), not every frame.
	var due := Engine.is_editor_hint() and Time.get_ticks_msec() - _looked >= 500
	if not found and (_found_sun != null or _look_again or due):
		_look_again = false
		_looked = Time.get_ticks_msec()
		_found_sun = SkyComposer.find_sun(_scene_root(), moon)
	return _found_sun


## The Environment whose light and fog the palette sets, or null.
func environment() -> Environment:
	if world_environment != null:
		return world_environment.environment
	if not is_inside_tree():
		return null
	var world := get_viewport().find_world_3d()
	if world == null:
		return null
	return world.environment if world.environment != null else world.fallback_environment


func _get_configuration_warnings() -> PackedStringArray:
	var out := PackedStringArray()
	if is_inside_tree() and sun_light() == null:
		out.append("No sun light: add a DirectionalLight3D (or set sun).")
	if moon != null and moon == sun_light():
		out.append("The moon light is the sun light: give the moon a DirectionalLight3D of its own, or none.")
	var p := drawn_palette()
	var sets_env := p.ambient_color != null or p.ambient_energy != null or p.exposure != null or p.fog_color != null
	if sets_env and is_inside_tree() and environment() == null:
		(
			out
			. append(
				"The palette sets the Environment's light, but there is none: add a WorldEnvironment (or set world_environment)."
			)
		)
	if is_inside_tree() and _scene_root() != null:
		for node in _scene_root().find_children("*", "SkyDayCycle", true, false):
			if node != self:
				out.append("Another SkyDayCycle (%s) turns the same day: keep one." % node.name)
				break
	var kit_file := KIT_FILES.warning(self, palette, "palette")
	if kit_file.contains(DEFAULT_PALETTE.resource_path.get_file()):
		kit_file += " Or leave palette empty: a copy of earth.tres of its own."
	if not kit_file.is_empty():
		out.append(kit_file)
	return out


func _scene_root() -> Node:
	if not is_inside_tree():
		return null
	if Engine.is_editor_hint():
		return get_tree().edited_scene_root
	return get_tree().root


func _on_node_added(node: Node) -> void:
	if node is DirectionalLight3D:
		_look_again = true


func _on_palette_changed() -> void:
	_dirty = true
	if not is_inside_tree():
		return
	update_configuration_warnings()
	# The sky's colours changed with no light moving: its reflections do not know.
	get_tree().call_group(SkyComposer.GROUP, &"refresh_reflections")


func _apply() -> void:
	var p := drawn_palette()
	var at := clock.palette_hour()
	var toward_sun := clock.sun_direction()
	var light := sun_light()
	# No sun light yet, or a light that comes later in the scene: try again next frame.
	_dirty = light == null or (moon != null and not moon.is_inside_tree())
	var before := _clear
	_clear = {}
	var shut := overcast()
	if light != null:
		var color: Color
		var strength: float
		if p.sun_color == null or p.sun_energy == null:
			var air := SkyAir.light(toward_sun)
			color = air["color"] as Color
			strength = air["energy"] as float
		color = SkyPalette.color_at(p.sun_color, at, color)
		strength = SkyPalette.value_at(p.sun_energy, at, strength) * _over_horizon(toward_sun)
		_turn(light, _stepped(toward_sun, clock.hour, clock.season))
		_light(light, color, sun_energy * strength, shut)
	if moon != null and moon.is_inside_tree():
		var toward_moon := clock.moon_direction()
		var phase := clock.moon_phase()
		# Hidden by day: its light is nothing next to the sun's, and a second shadow costs.
		var by_night := smoothstep(0.1, -0.1, toward_sun.y)
		var strength := (
			SkyPalette.value_at(p.moon_energy, at, 1.0) * clock.moon_lit() * _over_horizon(toward_moon) * by_night
		)
		_turn(moon, _stepped(toward_moon, clock.hour - phase * 24.0, clock.season * cos(phase * TAU)))
		if p.moon_color != null:
			_light(moon, SkyPalette.color_at(p.moon_color, at), moon_energy * strength, shut)
		else:
			_light(moon, moon.light_color, moon_energy * strength, shut, false)
	# A light it turned before (another sun now, a moon out of the tree) is the weather's no more.
	_let_go(before, _clear)
	SkyGlobals.write(&"skykit_day", Vector4(at, clock.moon_phase(), 0.0, 0.0), _written)
	var pole := clock.pole()
	SkyGlobals.write(&"skykit_pole", Vector4(pole.x, pole.y, pole.z, clock.stars_turn()), _written)
	if p.sky_top != null:
		SkyGlobals.write(&"skykit_day_top", SkyGlobals.linear(SkyPalette.color_at(p.sky_top, at)), _written)
	if p.sky_horizon != null:
		SkyGlobals.write(&"skykit_day_horizon", SkyGlobals.linear(SkyPalette.color_at(p.sky_horizon, at)), _written)
	if p.sky_ground != null:
		SkyGlobals.write(&"skykit_day_ground", SkyGlobals.linear(SkyPalette.color_at(p.sky_ground, at)), _written)
	if p.sky_glow != null:
		var glow := SkyPalette.color_at(p.sky_glow, at)
		SkyGlobals.write(&"skykit_day_glow", SkyGlobals.linear(glow, glow.a), _written)
	var was_day := _was_day
	_was_day = toward_sun.y > 0.0
	if _counted and was_day != _was_day and not Engine.is_editor_hint():
		if _was_day:
			sunrise.emit()
		else:
			sunset.emit()
	_counted = true


# Every frame: an Environment resource sends all of a group's values when one of them changes, so
# what this node set is written again.
func _write_environment() -> void:
	var env := environment()
	if env != _env:
		_give_back()
		_env = env
	if env == null:
		return
	var p := drawn_palette()
	var at := clock.palette_hour()
	var rid := env.get_rid()
	if p.ambient_color != null or p.ambient_energy != null:
		RenderingServer.environment_set_ambient_light(
			rid,
			SkyPalette.color_at(p.ambient_color, at, env.ambient_light_color),
			env.ambient_light_source as RenderingServer.EnvironmentAmbientSource,
			env.ambient_light_energy * SkyPalette.value_at(p.ambient_energy, at),
			env.ambient_light_sky_contribution,
			env.reflected_light_source as RenderingServer.EnvironmentReflectionSource
		)
		_env_wrote[&"ambient"] = true
	var fog := p.fog_color
	if fog == null and p.fog_follows_horizon:
		fog = p.sky_horizon
	var thicker := _storm_thickens()
	# Written while it was thicker: the storm may have passed, the resource's own density comes back.
	if fog != null or thicker != 1.0 or _env_wrote.has(&"fog"):
		RenderingServer.environment_set_fog(
			rid,
			env.fog_enabled,
			SkyPalette.color_at(fog, at, env.fog_light_color),
			env.fog_light_energy,
			env.fog_sun_scatter,
			fog_density(),
			env.fog_height,
			env.fog_height_density * thicker,
			env.fog_aerial_perspective,
			env.fog_sky_affect,
			env.fog_mode as RenderingServer.EnvironmentFogMode
		)
		_env_wrote[&"fog"] = true
	if p.exposure != null:
		var white := env.tonemap_agx_white if env.tonemap_mode == Environment.TONE_MAPPER_AGX else env.tonemap_white
		RenderingServer.environment_set_tonemap(
			rid,
			env.tonemap_mode as RenderingServer.EnvironmentToneMapper,
			env.tonemap_exposure * SkyPalette.value_at(p.exposure, at),
			white
		)
		_env_wrote[&"tonemap"] = true


# How many times thicker a storm makes the fog now: 1 with no weather.
func _storm_thickens() -> float:
	if storm_fog == 1.0 or weather == null or not weather.is_inside_tree():
		return 1.0
	return lerpf(1.0, storm_fog, weather.storm)


# A cover that crossed into or out of the overcast, or changed in it: the lights change.
func _follow_weather() -> void:
	var shut := overcast()
	if shut != _overcast_was:
		_overcast_was = shut
		_dirty = true


# Brings the lights up to date now, for a node that reads them before this one's _process this
# frame (a SkyComposer earlier in the tree, or on the scene's first frame): once a frame at most.
func _catch_up() -> void:
	if not is_inside_tree():
		return
	_follow_weather()
	var frame := Engine.get_process_frames()
	if _dirty and frame != _caught_frame:
		_caught_frame = frame
		_apply()


# Gives each light of `lights` (light: [Color, float]) that `kept` does not have its colour and
# energy before the weather: this node no longer turns it, so its weather leaves it.
func _let_go(lights: Dictionary, kept: Dictionary = {}) -> void:
	for light: Variant in lights:
		if kept.has(light) or not is_instance_valid(light):
			continue
		var lamp := light as DirectionalLight3D
		var clear: Array = lights[light]
		lamp.light_color = clear[0]
		lamp.light_energy = clear[1]
		lamp.visible = (clear[1] as float) > DARK


# Gives the Environment its own values back: setting one of a group sends the whole group again.
func _give_back() -> void:
	if is_instance_valid(_env):
		if _env_wrote.has(&"ambient"):
			_env.ambient_light_energy = _env.ambient_light_energy
		if _env_wrote.has(&"fog"):
			_env.fog_light_color = _env.fog_light_color
		if _env_wrote.has(&"tonemap"):
			_env.tonemap_exposure = _env.tonemap_exposure
	_env_wrote.clear()
	_env = null


# Lights `light` with `color` and `energy`, dimmed and greyed as far as the weather shuts it out
# (`tint` false: the colour is the light's own and stays as it is). The sky reads them undimmed.
func _light(light: DirectionalLight3D, color: Color, energy: float, shut: float, tint := true) -> void:
	_clear[light] = [color, energy]
	if tint:
		light.light_color = color.lerp(overcast_color, shut)
	light.light_energy = energy * lerpf(1.0, overcast_light, shut)
	light.visible = light.light_energy > DARK


# A light's direction, stepped by light_step degrees of its hour angle.
func _stepped(toward: Vector3, body_hour: float, declination: float) -> Vector3:
	if light_step <= 0.0:
		return toward
	return clock.direction(snappedf((body_hour - 12.0) * 15.0, light_step), declination)


# Points a light from `toward` (its +Z), keeping where it is.
func _turn(light: DirectionalLight3D, toward: Vector3) -> void:
	var up := Vector3.UP if absf(toward.y) < 0.999 else Vector3.FORWARD
	var basis := Basis.looking_at(-toward, up)
	if not light.global_basis.is_equal_approx(basis):
		light.global_basis = basis


# 1 over the horizon, 0 a few degrees under it: a light from under the ground lights nothing.
static func _over_horizon(toward: Vector3) -> float:
	return smoothstep(-0.06, 0.01, toward.y)
