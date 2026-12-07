extends SceneTree

## Writes SkyKit's recipes (addons/sky_kit/recipes/) from the layers below and the puff profiles
## (addons/sky_kit/puffs/) from SkyPuffProfile's presets: the source of the shipped looks.
##   godot --headless --path skykit_lab --script res://tools/make_recipes.gd
## Prints SKYKIT RECIPES <n> written.

const OUT := "res://addons/sky_kit/recipes"
const PUFFS := "res://addons/sky_kit/puffs"

var recipes := {
	"clear_day": clear_day,
	"toon": toon,
	"painted": painted,
	"pixel": pixel,
	"space": space,
	"aurora_night": aurora_night,
	"storm": storm,
	"cumulus": cumulus,
	"cirrus_and_cumulus": cirrus_and_cumulus,
	"overcast": overcast,
	"sunbeams": sunbeams,
	"volumetric_day": volumetric_day,
	"volumetric_sunset": volumetric_sunset,
	"cumulonimbus": cumulonimbus,
}


func _initialize() -> void:
	var made := 0
	for name: String in recipes:
		var recipe := SkyRecipe.new()
		var layers: Array[SkyLayer] = []
		for layer: SkyLayer in (recipes[name] as Callable).call():
			layers.append(layer)
		recipe.layers = layers
		var error := save(recipe, OUT.path_join(name + ".tres"))
		if error != OK:
			print("FAIL %s: %s" % [name, error_string(error)])
			continue
		made += 1
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(PUFFS))
	var profiles := {
		"cumulus": SkyPuffProfile.cumulus(),
		"toon": SkyPuffProfile.toon(),
		"pixel": SkyPuffProfile.pixel(),
		"storm": SkyPuffProfile.storm(),
	}
	for name: String in profiles:
		var error := save(profiles[name], PUFFS.path_join(name + ".tres"))
		if error != OK:
			print("FAIL puffs/%s: %s" % [name, error_string(error)])
			continue
		made += 1
	print("SKYKIT RECIPES %d written" % made)
	quit()


## Saves `resource` at `path` as the editor would: with its uid (the one the file had, or a new one)
## and its scripts' uids. The editor rewrites a shipped file that lacks them when a scene that uses
## it is saved.
static func save(resource: Resource, path: String) -> Error:
	# The uid in the file's header (a script run's uid cache does not know a file it wrote).
	var had := RegEx.create_from_string('^\\[gd_resource [^\\]]* uid="(uid://\\w+)"').search(
		FileAccess.get_file_as_string(path) if FileAccess.file_exists(path) else ""
	)
	var uid := ResourceUID.text_to_id(had.get_string(1)) if had != null else ResourceUID.create_id()
	var error := ResourceSaver.save(resource, path)
	if error != OK:
		return error
	error = ResourceSaver.set_uid(path, uid)
	if error != OK:
		return error
	var text := FileAccess.get_file_as_string(path)
	var scripts := RegEx.create_from_string('\\[ext_resource type="Script" path="([^"]+)"')
	for found in scripts.search_all(text):
		var script_path := found.get_string(1)
		var script_uid := FileAccess.get_file_as_string(script_path + ".uid").strip_edges()
		if script_uid.begins_with("uid://"):
			text = text.replace(
				found.get_string(), '[ext_resource type="Script" uid="%s" path="%s"' % [script_uid, script_path]
			)
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_string(text)
	return OK


## The sky that follows the sun with no palette: the air's light, the sun, the moon with its phase, stars.
func clear_day() -> Array:
	var air := SkyAtmosphere.new()
	air.ozone = 2.0
	return [air, SkyStars.new(), SkyMoon.new(), SkySun.new()]


## Flat colours from the day palette, a hard sun, sparkling stars, a flat moon, toon clouds in bands
## with an outline, round hills.
func toon() -> Array:
	var gradient := SkyGradient.new()
	gradient.colors_from = SkyGradient.Colors.DAY
	gradient.horizon_size = 0.45
	var stars := SkyStars.new()
	stars.shape = SkyStars.Shape.SPARKLE
	stars.twinkle = 0.5
	stars.size = 2.4
	var moon := SkyMoon.new()
	moon.detail = 0.25
	moon.size = 6.0
	moon.halo = 0.0
	var sun := SkySun.new()
	sun.size = 7.0
	sun.energy = 1.6
	sun.edge = 0.0
	sun.rim = 0.0
	sun.halo = 0.25
	sun.halo_size = 10.0
	var hills := SkyHills.new()
	hills.color = Color(0.32, 0.5, 0.42)
	hills.rows = 2
	hills.height = 4.0
	hills.roughness = 0.3
	hills.rim = 0.0
	var clouds := SkyClouds.new()
	clouds.style = SkyClouds.Style.TOON
	clouds.cover = 0.4
	clouds.size = 1400.0
	clouds.softness = 0.0
	clouds.detail = 0.25
	clouds.shade_color = Color(0.62, 0.68, 0.85)
	clouds.sky_tint = 0.4
	return [gradient, stars, moon, sun, clouds, hills]


## A painted sky: the day palette's colours with a rose band, brushy clouds in wide bands, mesas
## fading into haze.
func painted() -> Array:
	var gradient := SkyGradient.new()
	gradient.colors_from = SkyGradient.Colors.DAY
	gradient.middle = Color(0.86, 0.52, 0.62)
	gradient.middle_amount = 0.5
	gradient.horizon_size = 0.8
	var stars := SkyStars.new()
	stars.amount = 0.25
	var sun := SkySun.new()
	sun.size = 5.0
	sun.energy = 3.0
	sun.edge = 0.25
	var clouds := SkyClouds.new()
	clouds.style = SkyClouds.Style.PAINTED
	clouds.cover = 0.5
	clouds.size = 2400.0
	clouds.softness = 0.7
	clouds.stretch = 2.0
	clouds.detail = 0.3
	clouds.bands = 4
	clouds.shade_color = Color(0.6, 0.55, 0.7)
	clouds.sky_tint = 0.5
	var hills := SkyHills.new()
	hills.shape = SkyHills.Shape.MESAS
	hills.color = Color(0.36, 0.25, 0.32)
	hills.rows = 3
	hills.height = 6.0
	var haze := SkyHaze.new()
	haze.height = 6.0
	haze.density = 0.45
	return [gradient, stars, SkyMoon.new(), sun, clouds, hills, haze]


## Few colours, square stars and dithered clouds for pixel art.
func pixel() -> Array:
	var gradient := SkyGradient.new()
	gradient.colors_from = SkyGradient.Colors.DAY
	gradient.horizon_size = 0.35
	var stars := SkyStars.new()
	stars.shape = SkyStars.Shape.SQUARE
	stars.size = 3.0
	stars.colors = 0.0
	stars.twinkle = 0.6
	var moon := SkyMoon.new()
	moon.size = 7.0
	moon.detail = 0.4
	moon.halo = 0.0
	var sun := SkySun.new()
	sun.size = 8.0
	sun.energy = 1.4
	sun.edge = 0.0
	sun.rim = 0.0
	sun.halo = 0.0
	var hills := SkyHills.new()
	hills.shape = SkyHills.Shape.TREES
	hills.color = Color(0.13, 0.22, 0.2)
	hills.rows = 2
	hills.height = 3.0
	hills.rim = 0.0
	var clouds := SkyClouds.new()
	clouds.style = SkyClouds.Style.PIXEL
	clouds.cover = 0.42
	clouds.size = 1600.0
	clouds.softness = 0.3
	clouds.detail = 0.3
	clouds.bands = 3
	clouds.pixel_size = 4.0
	clouds.shade_color = Color(0.55, 0.6, 0.8)
	clouds.sky_tint = 0.5
	return [gradient, stars, moon, sun, clouds, hills]


## Deep space: always night, a galaxy band, nebulae, a ringed planet, the sun below the horizon too.
func space() -> Array:
	var black := SkyGradient.new()
	black.top = Color(0.0, 0.0, 0.0)
	black.horizon = Color(0.0, 0.0, 0.0)
	black.ground = Color(0.0, 0.0, 0.0)
	var nebula := SkySpace.new()
	nebula.day_visibility = 1.0
	nebula.below_horizon = true
	nebula.nebula_amount = 0.5
	nebula.band_amount = 0.25
	nebula.turn = 0.0
	var stars := SkyStars.new()
	stars.day_visibility = 1.0
	stars.horizon_fade = 0.0
	stars.twinkle = 0.0
	stars.amount = 0.7
	stars.turn = 0.0
	var planet := SkyPlanet.new()
	planet.day_visibility = 1.0
	planet.below_horizon = true
	var sun := SkySun.new()
	sun.below_horizon = true
	sun.halo = 0.2
	return [black, nebula, stars, planet, sun]


## A clear night of the air, with an aurora over dark hills.
func aurora_night() -> Array:
	var aurora := SkyAurora.new()
	var hills := SkyHills.new()
	hills.shape = SkyHills.Shape.PEAKS
	hills.color = Color(0.08, 0.1, 0.13)
	hills.height = 7.0
	hills.night_dark = 0.5
	var air := SkyAtmosphere.new()
	air.ozone = 2.0
	return [air, SkyStars.new(), aurora, SkyMoon.new(), SkySun.new(), hills]


## A storm: a dark sky, a low, thick deck that the weather's cover moves, and lightning under it. Add
## a SkyWeather: a storm over 0.35 throws strikes.
func storm() -> Array:
	var gradient := SkyGradient.new()
	gradient.top = Color(0.16, 0.19, 0.25)
	gradient.horizon = Color(0.34, 0.37, 0.42)
	gradient.ground = Color(0.2, 0.21, 0.22)
	var lightning := SkyLightning.new()
	var clouds := SkyClouds.new()
	clouds.height = 900.0
	clouds.thickness = 1400.0
	clouds.size = 2200.0
	clouds.softness = 0.7
	clouds.lit_color = Color(0.72, 0.75, 0.8)
	clouds.shade_color = Color(0.22, 0.24, 0.28)
	return [gradient, lightning, clouds]


## Fair-weather cumulus over the air's sky, casting shadows.
func cumulus() -> Array:
	var air := SkyAtmosphere.new()
	air.ozone = 2.0
	return [air, SkyStars.new(), SkyMoon.new(), SkySun.new(), SkyClouds.new()]


## High cirrus streaks over low cumulus.
func cirrus_and_cumulus() -> Array:
	var air := SkyAtmosphere.new()
	air.ozone = 2.0
	var cirrus := SkyClouds.new()
	cirrus.resource_name = "cirrus"
	cirrus.height = 8000.0
	cirrus.thickness = 300.0
	cirrus.size = 5000.0
	cirrus.stretch = 6.0
	cirrus.cover = 0.4
	cirrus.softness = 0.9
	cirrus.detail = 0.35
	cirrus.opacity = 0.55
	cirrus.drift = 1.6
	cirrus.reach = 120000.0
	cirrus.casts_shadows = false
	cirrus.light_steps = 1
	cirrus.translucency = 0.9
	cirrus.silver = 1.5
	var cumulus := SkyClouds.new()
	cumulus.resource_name = "cumulus"
	cumulus.cover = 0.35
	return [air, SkyStars.new(), SkyMoon.new(), SkySun.new(), cirrus, cumulus]


## A grey sky: thick, low, nearly closed.
func overcast() -> Array:
	var air := SkyAtmosphere.new()
	air.ozone = 2.0
	var deck := SkyClouds.new()
	deck.cover = 0.9
	deck.height = 1200.0
	deck.thickness = 2000.0
	deck.size = 3000.0
	deck.softness = 0.8
	deck.detail = 0.6
	deck.translucency = 0.15
	deck.silver = 0.4
	deck.shade_color = Color(0.5, 0.52, 0.56)
	deck.sky_tint = 0.3
	return [air, SkyStars.new(), SkyMoon.new(), SkySun.new(), deck]


## Broken clouds and rays of sunlight through them.
func sunbeams() -> Array:
	var air := SkyAtmosphere.new()
	air.ozone = 2.0
	var deck := SkyClouds.new()
	deck.cover = 0.6
	deck.thickness = 1200.0
	return [air, SkyStars.new(), SkyMoon.new(), SkySun.new(), deck, SkyRays.new()]


## Volumetric cumulus over a physical sky: flat dark bases, domed tops, silver edges toward the sun,
## far clouds melting into the air. In Compatibility (the web's) the clouds give way to 2D ones with
## the same numbers.
func volumetric_day() -> Array:
	var air := SkyAtmosphere.new()
	air.ozone = 2.0
	var clouds := SkyVolumetric.new()
	clouds.cover = 0.4
	return [air, SkyStars.new(), SkyMoon.new(), SkySun.new(), clouds]


## A high, thin deck of small clouds (altocumulus) that the low sun lights from under: golden at
## dusk, grey by day.
func volumetric_sunset() -> Array:
	var air := SkyAtmosphere.new()
	air.ozone = 2.0
	air.haze_density = 2.5
	var clouds := SkyVolumetric.new()
	clouds.bottom = 4500.0
	clouds.thickness = 900.0
	clouds.cloud_type = 0.2
	clouds.top_smooth = 0.3
	clouds.size = 2200.0
	clouds.cover = 0.6
	clouds.shape_size = 900.0
	clouds.detail_size = 260.0
	clouds.density = 0.008
	# A thin deck lit from under: no dark base.
	clouds.base_color = Color(0.88, 0.86, 0.85)
	clouds.forward = 0.7
	clouds.silver = 0.4
	return [air, SkyStars.new(), SkyMoon.new(), SkySun.new(), clouds]


## Towering storm clouds with anvils, far apart, dark underneath, raining, over a field of small
## cumulus (a second deck: decks one over another are drawn in the order each ray meets them); a
## SkyWeather's storm darkens them and its lightning lights them from inside.
func cumulonimbus() -> Array:
	var air := SkyAtmosphere.new()
	air.ozone = 2.0
	var clouds := SkyVolumetric.new()
	clouds.bottom = 1200.0
	clouds.thickness = 9000.0
	clouds.cloud_type = 1.0
	clouds.top_smooth = 0.3
	clouds.size = 9000.0
	clouds.cover = 0.22
	clouds.cover_variation = 0.6
	clouds.shape_size = 3500.0
	clouds.detail_size = 600.0
	clouds.base_color = Color(0.38, 0.39, 0.43)
	clouds.color_height = 0.5
	clouds.rain = 0.5
	clouds.fade = 60000.0
	clouds.far = 120000.0
	var field := SkyVolumetric.new()
	field.bottom = 1200.0
	field.thickness = 1500.0
	field.cloud_type = 0.4
	field.size = 2500.0
	field.cover = 0.18
	field.shape_size = 1300.0
	field.detail_size = 380.0
	field.fade = 60000.0
	field.casts_shadows = false
	return [air, SkyMoon.new(), SkySun.new(), SkyLightning.new(), clouds, field]
