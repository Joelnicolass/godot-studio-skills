@tool
@icon("res://addons/sky_kit/icons/sky_composer.svg")
class_name SkyComposer
extends Node
## Draws a sky made of layers in place of the Environment's own sky, in every renderer (the web's
## Compatibility included) and in the editor. Its [member recipe] (the core) stacks the layers and
## writes one sky shader from them; this node compiles it, gives it its values and follows the sun
## and the moon.
##
## Everything that moves (the time, the sun, the moon, the wind, a SkyDayCycle's palette) reaches
## the sky as global shader uniforms (SkyGlobals): the sky moves every frame, and its reflections (the ambient
## and reflected light that come from the sky) follow every [member reflections_every] seconds, so a
## moving sun does not re-render them every frame. A change to the look, or a sun that jumps (a new
## hour set, a game loaded), re-renders them at once; a new shader again a few times over the next
## seconds, while it compiles.
##
## The Environment resource is not touched (nothing is saved): the sky is set on its RenderingServer
## side while this node is in the tree, and given back when it leaves. [method bake] keeps the
## shader and its material as files, to use without the composer or to edit by hand.

## The recipe a composer with none draws (a copy of its own).
const DEFAULT_RECIPE := preload("res://addons/sky_kit/recipes/clear_day.tres")
# Warns about one of the kit's own files used as it is in a game's scene.
const KIT_FILES := preload("res://addons/sky_kit/core/sky_kit_files.gd")
## The group every SkyComposer in the tree is in (a SkyCloudPass or a SkyCloudBuffer finds its decks
## through it).
const GROUP := &"sky_kit_composers"
## Where the sun is when there is no sun light: straight down, so the sky is at night.
const NO_SUN := Vector3.DOWN
## A sun that moves more than this in one frame jumped: the reflections follow at once.
const JUMP_RADIANS := 0.087
# Seconds after a new shader at which the reflections are re-rendered again: its first frames may draw
# before it is compiled (Forward+ and Mobile compile in the background), and the sun may never move.
const AFTER_SHADER_S: Array[float] = [0.25, 1.0, 3.0]
## The sky's light on the clouds (skykit_air) is worked out again when the sun or the moon moves
## more than this.
const AIR_RADIANS := 0.002
## Over this height (sin of 5 degrees) the sun light tells the sun's light before the air
## (skykit_sun_space); lower, the last one is kept.
const SUN_SPACE_HEIGHT := 0.087

## The layers, back to front (the core). Empty: a copy of recipes/clear_day.tres of its own. A recipe
## is a resource: composers that share one share its changes.
@export var recipe: SkyRecipe:
	set(value):
		if recipe != null and recipe.changed.is_connected(_on_recipe_changed):
			recipe.changed.disconnect(_on_recipe_changed)
		recipe = value
		if recipe != null:
			recipe.changed.connect(_on_recipe_changed)
		_on_recipe_changed()
## The sun's light: the sky's sun, its colour and the day's glow follow it. Empty: the sun light of
## the scene's SkyDayCycle, or else the first DirectionalLight3D of the scene that shows in the sky;
## none, and it is night.
@export var sun: DirectionalLight3D:
	set(value):
		sun = value
		update_configuration_warnings()
## The moon's light. Empty: the moon light of the scene's SkyDayCycle; none, and the moon is opposite
## the sun, with no light of its own.
@export var moon: DirectionalLight3D
## Where the sky is seen from: the clouds' parallax and flying through them follow it. Empty: the
## viewport's camera (in the editor, the 3D view's).
@export var camera: Camera3D
## The WorldEnvironment whose sky this draws. Empty: the environment the world uses.
@export var world_environment: WorldEnvironment:
	set(value):
		world_environment = value
		update_configuration_warnings()
## Shows the sky in the editor's 3D view.
@export var preview_in_editor := true:
	set(value):
		preview_in_editor = value
		if is_inside_tree() and Engine.is_editor_hint():
			if value:
				_attach()
			else:
				_detach()
## Keeps the sky's shader and its material as files (bake_path).
@export_tool_button("Bake to files", "Save") var bake_button: Callable = _bake_in_editor
## Where Bake writes the shader (the material goes next to it, as .tres). Empty: next to the scene.
@export_file("*.gdshader") var bake_path := ""

@export_group("Time")
## How fast the sky's own motion runs (drifting clouds, twinkling stars, auroras): 0 still.
@export_range(0.0, 10.0, 0.01, "or_greater") var time_scale := 1.0
## Runs the sky's own motion in the editor too.
@export var animate_in_editor := false
## The wind that carries the clouds, in metres a second: x toward +X, y toward +Z (skykit_wind).
@export var wind := Vector2(12.0, 4.0):
	set(value):
		# The clouds go on from where they are.
		_wind_base += (wind - value) * time
		wind = value
## How fast the clouds change shape as they go (they form, grow and melt away; their billows boil): 1
## a cloud becomes another in about two minutes, 2 in one, 0 never (only the wind moves them). Every
## kind of cloud and their shadows follow it (skykit_evolution).
@export_range(0.0, 10.0, 0.01, "or_greater") var cloud_evolution := 1.0:
	set(value):
		# The clouds go on from the shapes they have.
		_evolution_base += (cloud_evolution - value) * time
		cloud_evolution = value

@export_group("Reflections")
## How often the reflections and the sky's ambient light follow a moving sun or moon, in seconds; 0:
## only when the look changes. The sky itself moves every frame.
@export_range(0.0, 10.0, 0.05, "suffix:s") var reflections_every := 1.0
## How big the reflections are: small is cheap and enough for anything not mirror-like.
@export var reflections_size: Sky.RadianceSize = Sky.RADIANCE_SIZE_64:
	set(value):
		reflections_size = value
		_sky.radiance_size = value
## How they are re-rendered: Incremental spreads the work over a few frames (and so cannot refresh
## more often than that), High Quality does it in one frame.
@export var reflections_mode: Sky.ProcessMode = Sky.PROCESS_MODE_INCREMENTAL:
	set(value):
		reflections_mode = value
		_sky.process_mode = value

## The sky's own time, in seconds (skykit_time): it advances by time_scale. [method sync] sets it
## from a shared clock. Shaders get it in 32 bits: after about a day and a half of it (at time_scale
## 1) stars and auroras move in steps; a game that runs that long syncs it back to a new start.
var time := 0.0

var _sky := Sky.new()
var _material := ShaderMaterial.new()
var _code := ""
var _values := {}
var _dirty := true
var _env: Environment
var _attached := false
var _found_sun: DirectionalLight3D
var _found_cycle: SkyDayCycle
# A light or a SkyDayCycle came into the tree: the sun may be another one.
var _look_again := true
var _looked := -1000
var _own_recipe: SkyRecipe
# Re-render the reflections on the next frame, whatever reflections_every says.
var _refresh_now := false
# The sun's light before the air is worked out again when the sun moves (SkyAir.through is a march).
var _space_dir := Vector3.ZERO
var _space_air := Color.WHITE
var _written := {}
var _moved := false
var _since_refresh := 0.0
# The sun's direction last frame: a jump (a new hour set, a game loaded) refreshes at once.
var _last_sun := Vector3.ZERO
var _refreshes := 0
var _since_shader := INF
var _renderer := RenderingServer.get_current_rendering_method()
var _wind_base := Vector2.ZERO
var _evolution_base := 0.0
var _deck: Array[Vector4] = [Vector4.ZERO, Vector4(1.0, 0.0, 1.0, 0.0)]
var _air_dirty := true
var _air_sun := Vector3.ZERO
var _air_moon := Vector3.ZERO
var _air_moon_light := Color()
var _air := {}
var _sun_space := Vector3.ZERO
var _sun_space_known := false


func _init() -> void:
	_sky.radiance_size = reflections_size
	_sky.process_mode = reflections_mode
	_sky.sky_material = _material


func _enter_tree() -> void:
	SkyGlobals.declare()
	add_to_group(GROUP)
	# What it wrote before it left may have been written over since.
	_written.clear()
	_look_again = true
	if not get_tree().node_added.is_connected(_on_node_added):
		get_tree().node_added.connect(_on_node_added)
	if recipe == null:
		_on_recipe_changed()
	_apply()
	if _shown():
		_attach()
	_write_globals(0.0)


func _exit_tree() -> void:
	if get_tree().node_added.is_connected(_on_node_added):
		get_tree().node_added.disconnect(_on_node_added)
	_detach()
	# No deck: shadows and mesh clouds that follow the deck have none to follow.
	_written.clear()
	SkyGlobals.write(&"skykit_deck", Vector4.ZERO, _written)
	SkyGlobals.write(&"skykit_deck_shape", Vector4(1.0, 0.0, 1.0, 0.0), _written)


func _process(delta: float) -> void:
	if not _shown():
		return
	if not Engine.is_editor_hint() or animate_in_editor:
		time += delta * time_scale
	# Make Unique (Recursive) puts the copies of the layers in the recipe's array in place, unheard:
	# the recipe emits changed if it finds any.
	if Engine.is_editor_hint():
		drawn_recipe()._sky_hear_layers()
	if _dirty:
		_apply()
	_attach()
	_write_globals(delta)


## Sets the sky's own time from the seconds since a shared start: every machine that gives it the
## same seconds, with the same [member wind], [member cloud_evolution] and [member time_scale], sees
## the same clouds in the same place and shape (send the seconds, not the clouds). The clouds go
## where the wind of now would have taken them.
func sync(seconds: float) -> void:
	_wind_base = Vector2.ZERO
	_evolution_base = 0.0
	time = seconds * time_scale


## The sky's material (a ShaderMaterial with the recipe's shader): read it, do not keep it, it is
## rewritten when the recipe changes.
func material() -> ShaderMaterial:
	if _dirty:
		_apply()
	return _material


## The recipe drawn: [member recipe], or a copy of recipes/clear_day.tres of its own.
func drawn_recipe() -> SkyRecipe:
	if recipe != null:
		return recipe
	if _own_recipe == null:
		_own_recipe = DEFAULT_RECIPE.duplicate(true)
		_own_recipe.changed.connect(_on_recipe_changed)
	return _own_recipe


## The first layer of a class in the recipe (`composer.layer(SkySun).size = 3.0`), or null.
func layer(type: Script) -> SkyLayer:
	return drawn_recipe().layer(type)


## Re-renders the reflections and the sky's ambient light on the next frame (after a change the
## composer does not see, like a SkyDayCycle's palette with a sun that stays put).
func refresh_reflections() -> void:
	_refresh_now = true


## The light the sky's sun follows: [member sun], the scene's SkyDayCycle's, or the first
## DirectionalLight3D of the scene that shows in the sky, or null (also while [member sun] is out of
## the tree: one that comes later in the scene).
func sun_light() -> DirectionalLight3D:
	if sun != null:
		return sun if sun.is_inside_tree() else null
	_look_around()
	if _found_cycle != null:
		return _found_cycle.sun_light()
	return _found_sun


## The light the sky's moon follows: [member moon], or the scene's SkyDayCycle's, or null (the moon
## is then opposite the sun; also while the light is out of the tree).
func moon_light() -> DirectionalLight3D:
	var lamp := moon
	if lamp == null:
		_look_around()
		lamp = _found_cycle.moon if _found_cycle != null else null
	return lamp if lamp != null and lamp.is_inside_tree() else null


## The first DirectionalLight3D under `root` that shows in the sky (its sky_mode is not Light Only),
## other than `skip`, or null: the sun of a composer, or of a SkyDayCycle, that has none set.
static func find_sun(root: Node, skip: Node = null) -> DirectionalLight3D:
	if root == null:
		return null
	for node in root.find_children("*", "DirectionalLight3D", true, false):
		var light := node as DirectionalLight3D
		if light != skip and light.sky_mode != DirectionalLight3D.SKY_MODE_LIGHT_ONLY:
			return light
	return null


## The Environment whose sky this draws, or null.
func environment() -> Environment:
	if world_environment != null:
		return world_environment.environment
	if not is_inside_tree():
		return null
	var world := get_viewport().find_world_3d()
	if world == null:
		return null
	return world.environment if world.environment != null else world.fallback_environment


## Writes the sky's shader to `path` (.gdshader) and its material next to it (.tres, with the values
## it has now), to use in a Sky without the composer or to edit by hand. The shader still includes
## SkyKit's files and reads its globals (Project Settings > Shader Globals): without a composer, they
## keep their defaults.
func bake(path: String) -> Error:
	if _dirty:
		_apply()
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_string(_code)
	file.close()
	var shader := Shader.new()
	shader.code = _code
	shader.take_over_path(path)
	var baked := ShaderMaterial.new()
	baked.shader = shader
	for name: StringName in _values:
		baked.set_shader_parameter(name, _values[name])
	return ResourceSaver.save(baked, path.get_basename() + ".tres")


## The SkyVolumetric decks of the recipe of the first SkyComposer under [param root] (itself
## included) that has any, in the recipe's order (empty: none). What a SkyCloudPass and a
## SkyCloudBuffer draw when they are given no clouds. Untyped: in Godot 4.7.2 a typed array of a
## script class returned here keeps objects alive at exit.
static func decks_in(root: Node) -> Array:
	var out: Array = []
	if root == null:
		return out
	var composers: Array[Node] = []
	if root.is_inside_tree():
		# The group, not a walk through the scene: a pass and a buffer ask every half second.
		for node in root.get_tree().get_nodes_in_group(GROUP):
			if node == root or root.is_ancestor_of(node):
				composers.append(node)
	else:
		composers = root.find_children("*", "SkyComposer", true, false)
		if root is SkyComposer:
			composers.push_front(root)
	for node in composers:
		for layer in (node as SkyComposer).drawn_recipe().layers:
			if layer is SkyVolumetric:
				out.append(layer)
		if not out.is_empty():
			return out
	return out


func _get_configuration_warnings() -> PackedStringArray:
	var out := PackedStringArray()
	if is_inside_tree() and environment() == null:
		out.append("No Environment to draw the sky in: add a WorldEnvironment (or set world_environment).")
	var drawn := drawn_recipe().drawn(_renderer)
	if drawn.is_empty():
		out.append("The recipe draws nothing here: add layers, or switch one on.")
	for each in drawn_recipe().layers:
		if each != null and each.enabled and not each._sky_runs_on(_renderer) and each._sky_fallback() == null:
			out.append("%s does not draw with this renderer (%s) and has no fallback." % [each.sky_name(), _renderer])
	for i in range(1, drawn.size()):
		if drawn[i]._sky_kind() == SkyLayer.Kind.BACKGROUND:
			out.append(
				"%s is a background: it covers the %d layer(s) before it. Move it first." % [drawn[i].sky_name(), i]
			)
	if is_inside_tree() and sun_light() == null:
		out.append("No sun: no DirectionalLight3D in the scene shows in the sky, so it is night. Set sun.")
	if is_inside_tree() and _scene_root() != null:
		for node in _scene_root().find_children("*", "SkyComposer", true, false):
			if node != self:
				out.append("Another SkyComposer (%s) writes the same sky globals: keep one." % node.name)
				break
	var kit_file := KIT_FILES.warning(self, recipe, "recipe")
	if not kit_file.is_empty():
		out.append(kit_file)
	return out


# Finds the scene's day cycle and sun light again when one left, and every half second while there
# is none (one may be added).
func _look_around() -> void:
	if not is_inside_tree():
		return
	var cycle_ok := is_instance_valid(_found_cycle) and _found_cycle.is_inside_tree()
	var sun_ok := is_instance_valid(_found_sun) and _found_sun.is_inside_tree()
	if cycle_ok and sun_ok:
		return
	var lost := (_found_cycle != null and not cycle_ok) or (_found_sun != null and not sun_ok)
	# In the editor also every half second: a light's Sky Mode may change.
	var due := Engine.is_editor_hint() and Time.get_ticks_msec() - _looked >= 500
	if not lost and not _look_again and not due:
		return
	_look_again = false
	_looked = Time.get_ticks_msec()
	_found_cycle = get_tree().get_first_node_in_group(SkyDayCycle.GROUP) as SkyDayCycle
	_found_sun = find_sun(_scene_root())


func _shown() -> bool:
	return is_inside_tree() and (not Engine.is_editor_hint() or preview_in_editor)


func _scene_root() -> Node:
	if not is_inside_tree():
		return null
	if Engine.is_editor_hint():
		return get_tree().edited_scene_root
	return get_tree().root


func _on_node_added(node: Node) -> void:
	if node is DirectionalLight3D or node is SkyDayCycle:
		_look_again = true


func _on_recipe_changed() -> void:
	_dirty = true
	if is_inside_tree():
		update_configuration_warnings()


func _apply() -> void:
	_dirty = false
	var drawn := drawn_recipe()
	var code := drawn.shader_code(_renderer)
	if code != _code:
		_code = code
		# A new shader each time: a material whose shader was made empty and given code later draws
		# nothing (Godot 4.7).
		var shader := Shader.new()
		shader.code = code
		_material.shader = shader
		_material.set_shader_parameter(&"skykit_refresh", float(_refreshes))
		_values.clear()
		_since_shader = 0.0
	var values := drawn.values(_renderer)
	for name: StringName in values:
		var value: Variant = values[name]
		if not _values.has(name) or _values[name] != value or typeof(_values[name]) != typeof(value):
			_material.set_shader_parameter(name, value)
	_values = values
	_since_refresh = 0.0
	_air_dirty = true
	_deck = [Vector4.ZERO, Vector4(1.0, 0.0, 1.0, 0.0)]
	for each in drawn.drawn(_renderer):
		var cast := each._sky_deck()
		if cast.size() == 2:
			_deck = cast
			break


func _attach() -> void:
	var env := environment()
	if env != _env:
		_detach()
		_env = env
	if _env == null:
		return
	RenderingServer.environment_set_background(_env.get_rid(), RenderingServer.ENV_BG_SKY)
	RenderingServer.environment_set_sky(_env.get_rid(), _sky.get_rid())
	_attached = true


func _detach() -> void:
	if _attached and is_instance_valid(_env):
		RenderingServer.environment_set_sky(_env.get_rid(), _env.sky.get_rid() if _env.sky != null else RID())
		RenderingServer.environment_set_background(
			_env.get_rid(), _env.background_mode as RenderingServer.EnvironmentBG
		)
	_attached = false
	_env = null


func _write_globals(delta: float) -> void:
	SkyGlobals.write(&"skykit_time", time, _written)
	var eye := _eye()
	if eye != null:
		var place := eye.global_position
		SkyGlobals.write(&"skykit_camera", Vector4(place.x, place.y, place.z, 0.0), _written)
	var carried := _wind_base + wind * time
	SkyGlobals.write(&"skykit_wind", Vector4(carried.x, carried.y, wind.x, wind.y), _written)
	SkyGlobals.write(&"skykit_evolution", _evolution_base + cloud_evolution * time, _written)
	SkyGlobals.write(&"skykit_deck", _deck[0], _written)
	SkyGlobals.write(&"skykit_deck_shape", _deck[1], _written)
	var light := sun_light()
	var sun_dir := NO_SUN
	var sun_energy := 0.0
	var sun_color := Vector4(1.0, 0.9, 0.75, 0.0)
	var sun_tint := Color.WHITE
	if light != null:
		sun_dir = light.global_basis.z.normalized()
		sun_tint = _sky_color(light)
		sun_energy = _sky_energy(light)
		sun_color = SkyGlobals.linear(sun_tint, deg_to_rad(light.light_angular_distance))
	var moon_dir := -sun_dir
	var moon_energy := 0.0
	var moon_color := Vector4(0.55, 0.65, 1.0, 0.0)
	var moon_lamp := moon_light()
	if moon_lamp != null:
		moon_dir = moon_lamp.global_basis.z.normalized()
		moon_energy = _sky_energy(moon_lamp)
		moon_color = SkyGlobals.linear(_sky_color(moon_lamp), deg_to_rad(moon_lamp.light_angular_distance))
	var moved := SkyGlobals.write(&"skykit_sun", Vector4(sun_dir.x, sun_dir.y, sun_dir.z, sun_energy), _written)
	moved = SkyGlobals.write(&"skykit_sun_color", sun_color, _written) or moved
	moved = (
		SkyGlobals.write(&"skykit_moon", Vector4(moon_dir.x, moon_dir.y, moon_dir.z, moon_energy), _written) or moved
	)
	moved = SkyGlobals.write(&"skykit_moon_color", moon_color, _written) or moved
	_moved = _moved or moved
	var moon_light := Color(moon_color.x, moon_color.y, moon_color.z) * moon_energy
	_write_air(light, sun_tint, sun_dir, sun_energy, moon_dir, moon_light)
	_since_refresh += delta
	if _since_shader < AFTER_SHADER_S[-1]:
		var before := _since_shader
		_since_shader += delta
		for at in AFTER_SHADER_S:
			if before < at and _since_shader >= at:
				_refresh_now = true
	# A jump would show the old sky's light for up to reflections_every: refresh now.
	if _last_sun != Vector3.ZERO and sun_dir.angle_to(_last_sun) > JUMP_RADIANS:
		_refresh_now = true
	_last_sun = sun_dir
	if _refresh_now or (_moved and reflections_every > 0.0 and _since_refresh >= reflections_every):
		_refresh_now = false
		_moved = false
		_since_refresh = 0.0
		_refreshes += 1
		_material.set_shader_parameter(&"skykit_refresh", float(_refreshes))


# The air the clouds see (skykit_air, skykit_air_light, skykit_sun_space): the first background's
# light (SkyLayer._sky_light) when the sun or the moon moved, the Environment's fog every frame.
func _write_air(
	light: DirectionalLight3D, sun_tint: Color, sun_dir: Vector3, sun_energy: float, moon_dir: Vector3, moon: Color
) -> void:
	var moved := (
		_air_dirty
		or sun_dir.angle_to(_air_sun) > AIR_RADIANS
		or moon_dir.angle_to(_air_moon) > AIR_RADIANS
		or not moon.is_equal_approx(_air_moon_light)
	)
	if moved:
		_air_dirty = false
		_air_sun = sun_dir
		_air_moon = moon_dir
		_air_moon_light = moon
		_air = {}
		for each in drawn_recipe().drawn(_renderer):
			if each._sky_kind() == SkyLayer.Kind.BACKGROUND:
				_air = each._sky_light(sun_dir, moon_dir, moon)
				break
		if _air.is_empty():
			var top: Vector4 = SkyGlobals.value(&"skykit_day_top")
			var low: Vector4 = SkyGlobals.value(&"skykit_day_horizon")
			_air = {
				"horizon": Color(low.x, low.y, low.z),
				"above": Color(top.x + low.x, top.y + low.y, top.z + low.z) * 0.5,
				"adapt": 1.0,
			}
	var env := environment()
	var fog := 0.0
	if env != null and env.fog_enabled and env.fog_mode == Environment.FOG_MODE_EXPONENTIAL:
		fog = env.fog_density
	var horizon: Color = _air["horizon"]
	var above: Color = _air["above"]
	SkyGlobals.write(&"skykit_air", Vector4(horizon.r, horizon.g, horizon.b, fog), _written)
	SkyGlobals.write(&"skykit_air_light", Vector4(above.r, above.g, above.b, 0.0), _written)
	var space := _sun_in_space(light, sun_tint, sun_dir, sun_energy)
	SkyGlobals.write(&"skykit_sun_space", Vector4(space.x, space.y, space.z, float(_air["adapt"])), _written)


# A light's colour and energy as the sky takes them: a SkyDayCycle's lights, while its weather dims
# them, as they are before it (the clouds above the cover are in full sun); any other light, and
# those with no overcast, as they are (the game may hide them or change them).
func _sky_color(light: DirectionalLight3D) -> Color:
	var cycle := _cycle_dimming(light)
	return cycle.clear_color(light) if cycle != null else light.light_color


func _sky_energy(light: DirectionalLight3D) -> float:
	var cycle := _cycle_dimming(light)
	if cycle == null:
		return light.light_energy if light.is_visible_in_tree() else 0.0
	# The cycle hides a light it dims to nothing; a hidden parent is the game's.
	var parent := light.get_parent() as Node3D
	return cycle.clear_energy(light) if parent == null or parent.is_visible_in_tree() else 0.0


# The SkyDayCycle that turns `light` and whose weather dims it now, or null.
func _cycle_dimming(light: DirectionalLight3D) -> SkyDayCycle:
	_look_around()
	if not is_instance_valid(_found_cycle) or not _found_cycle.is_inside_tree():
		return null
	# turns() first: it brings the cycle's lights up to date when it has not had its turn yet.
	if _found_cycle.turns(light) and _found_cycle.overcast() > 0.0:
		return _found_cycle
	return null


# The sun's light before the air: what reaches the ground (the light's colour and energy) with the
# air's share given back. Low, the air's share is too uncertain: the last one is kept.
func _sun_in_space(light: DirectionalLight3D, tint: Color, sun_dir: Vector3, sun_energy: float) -> Vector3:
	if light == null:
		return Vector3.ZERO
	if sun_dir.y > SUN_SPACE_HEIGHT:
		var lit := tint.srgb_to_linear() * sun_energy
		if _space_dir == Vector3.ZERO or sun_dir.angle_to(_space_dir) > AIR_RADIANS:
			_space_dir = sun_dir
			_space_air = SkyAir.through(sun_dir)
		var air := _space_air
		_sun_space = Vector3(lit.r / maxf(air.r, 0.02), lit.g / maxf(air.g, 0.02), lit.b / maxf(air.b, 0.02))
		_sun_space_known = true
	elif not _sun_space_known:
		# Set below it from the start: a sun as strong as the day cycle's, or 1.
		_look_around()
		var strength := _found_cycle.sun_energy if _found_cycle != null else 1.0
		return Vector3.ONE * strength
	return _sun_space


func _bake_in_editor() -> void:
	var path := bake_path
	if path.is_empty():
		var scene := (
			get_tree().edited_scene_root.scene_file_path
			if is_inside_tree() and get_tree().edited_scene_root != null
			else ""
		)
		if scene.is_empty():
			push_warning("SkyKit: save the scene first, or set bake_path")
			return
		path = scene.get_basename() + "_sky.gdshader"
	var error := bake(path)
	if error != OK:
		push_error("SkyKit: could not bake to %s (%s)" % [path, error_string(error)])
		return
	print("SkyKit: baked %s and %s" % [path, path.get_basename() + ".tres"])
	# Looked up by name: EditorInterface is not in an exported game.
	var editor := Engine.get_singleton(&"EditorInterface") if Engine.is_editor_hint() else null
	if editor != null:
		(editor.call(&"get_resource_filesystem") as Object).call(&"scan")


# The camera the sky is seen from: camera, else the editor's 3D view, else the viewport's.
func _eye() -> Camera3D:
	if camera != null and camera.is_inside_tree():
		return camera
	if not is_inside_tree():
		return null
	if Engine.is_editor_hint():
		# Looked up by name: EditorInterface is not in an exported game.
		var editor := Engine.get_singleton(&"EditorInterface")
		if editor == null:
			return null
		var viewport: SubViewport = editor.call(&"get_editor_viewport_3d", 0)
		return viewport.get_camera_3d() if viewport != null else null
	return get_viewport().get_camera_3d()
