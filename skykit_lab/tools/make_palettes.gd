extends SceneTree

## Writes SkyKit's day palettes (addons/sky_kit/palettes/) from the stops below: the source of the
## shipped days. Hours: 6 is sunrise and 18 sunset (a clock stretches them to the season).
##   godot --headless --path skykit_lab --script res://tools/make_palettes.gd
## Prints SKYKIT PALETTES <n> written.

const OUT := "res://addons/sky_kit/palettes"
# Saves as the editor would (with the uids).
const Recipes := preload("res://tools/make_recipes.gd")

var palettes := {
	"earth": earth,
	"toon": toon,
}


func _initialize() -> void:
	var made := 0
	for name: String in palettes:
		var palette := (palettes[name] as Callable).call() as SkyPalette
		var error := Recipes.save(palette, OUT.path_join(name + ".tres"))
		if error != OK:
			print("FAIL %s: %s" % [name, error_string(error)])
			continue
		made += 1
	print("SKYKIT PALETTES %d written" % made)
	quit()


## Earth's day: the sun light coloured by the air, sky colours close to the air's (for skies drawn
## with the day's colours), a cool moonlight. The Environment keeps its own light and fog.
func earth() -> SkyPalette:
	var p := SkyPalette.new()
	p.sky_top = _gradient(
		{
			0.0: Color(0.012, 0.018, 0.045),
			4.5: Color(0.02, 0.03, 0.08),
			5.5: Color(0.1, 0.14, 0.3),
			6.0: Color(0.22, 0.3, 0.55),
			7.0: Color(0.26, 0.44, 0.78),
			12.0: Color(0.22, 0.45, 0.85),
			17.0: Color(0.26, 0.44, 0.78),
			18.0: Color(0.24, 0.27, 0.52),
			18.5: Color(0.1, 0.12, 0.28),
			19.5: Color(0.02, 0.03, 0.08),
			24.0: Color(0.012, 0.018, 0.045),
		}
	)
	var horizon := {
		0.0: Color(0.03, 0.04, 0.09),
		4.5: Color(0.05, 0.06, 0.12),
		5.5: Color(0.42, 0.32, 0.4),
		6.0: Color(0.98, 0.62, 0.4),
		7.0: Color(0.85, 0.8, 0.78),
		8.0: Color(0.72, 0.83, 0.93),
		16.0: Color(0.74, 0.83, 0.92),
		17.0: Color(0.88, 0.78, 0.66),
		18.0: Color(0.98, 0.52, 0.28),
		18.5: Color(0.55, 0.3, 0.32),
		19.5: Color(0.06, 0.06, 0.13),
		24.0: Color(0.03, 0.04, 0.09),
	}
	p.sky_horizon = _gradient(horizon)
	p.sky_ground = _gradient(_darker(horizon, 0.6))
	p.sky_glow = _gradient(
		{
			0.0: Color(1.0, 0.55, 0.3, 0.0),
			5.0: Color(1.0, 0.5, 0.3, 0.0),
			6.0: Color(1.0, 0.6, 0.35, 0.9),
			8.0: Color(1.0, 0.85, 0.7, 0.25),
			12.0: Color(1.0, 0.95, 0.85, 0.15),
			16.0: Color(1.0, 0.85, 0.7, 0.25),
			18.0: Color(1.0, 0.5, 0.25, 0.9),
			19.0: Color(1.0, 0.45, 0.3, 0.0),
			24.0: Color(1.0, 0.55, 0.3, 0.0),
		}
	)
	p.moon_color = _gradient({0.0: Color(0.62, 0.72, 1.0)})
	p.fog_follows_horizon = false
	return p


## A cartoon day: flat saturated colours, a warm sun light that fades at dusk, a coloured ambient
## light (for an Environment whose ambient source is a colour), fog the colour of the horizon.
func toon() -> SkyPalette:
	var p := SkyPalette.new()
	p.sky_top = _gradient(
		{
			0.0: Color(0.07, 0.08, 0.22),
			5.0: Color(0.1, 0.1, 0.28),
			6.0: Color(0.45, 0.4, 0.75),
			7.0: Color(0.3, 0.58, 0.98),
			17.0: Color(0.3, 0.58, 0.98),
			18.0: Color(0.5, 0.38, 0.72),
			19.0: Color(0.1, 0.1, 0.28),
			24.0: Color(0.07, 0.08, 0.22),
		}
	)
	var horizon := {
		0.0: Color(0.16, 0.18, 0.38),
		5.0: Color(0.22, 0.2, 0.42),
		6.0: Color(1.0, 0.72, 0.55),
		7.0: Color(0.68, 0.88, 1.0),
		17.0: Color(0.68, 0.88, 1.0),
		18.0: Color(1.0, 0.55, 0.45),
		19.0: Color(0.22, 0.2, 0.42),
		24.0: Color(0.16, 0.18, 0.38),
	}
	p.sky_horizon = _gradient(horizon)
	p.sky_ground = _gradient(_darker(horizon, 0.7))
	p.sky_glow = _gradient(
		{
			0.0: Color(1.0, 0.6, 0.4, 0.0),
			5.5: Color(1.0, 0.6, 0.4, 0.0),
			6.0: Color(1.0, 0.7, 0.45, 0.7),
			7.5: Color(1.0, 0.9, 0.7, 0.0),
			16.5: Color(1.0, 0.8, 0.6, 0.0),
			18.0: Color(1.0, 0.55, 0.4, 0.8),
			18.5: Color(1.0, 0.5, 0.4, 0.0),
			24.0: Color(1.0, 0.6, 0.4, 0.0),
		}
	)
	p.sun_color = _gradient(
		{
			0.0: Color(1.0, 0.6, 0.45),
			6.0: Color(1.0, 0.7, 0.5),
			8.0: Color(1.0, 0.95, 0.88),
			16.0: Color(1.0, 0.95, 0.88),
			18.0: Color(1.0, 0.62, 0.45),
			24.0: Color(1.0, 0.6, 0.45),
		}
	)
	p.sun_energy = _curve({0.0: 0.0, 5.8: 0.0, 6.5: 0.8, 8.0: 1.0, 16.0: 1.0, 17.5: 0.8, 18.2: 0.0, 24.0: 0.0})
	p.moon_color = _gradient({0.0: Color(0.55, 0.62, 1.0)})
	p.ambient_color = _gradient(
		{
			0.0: Color(0.28, 0.32, 0.6),
			5.5: Color(0.3, 0.32, 0.6),
			6.5: Color(0.75, 0.65, 0.7),
			8.0: Color(0.62, 0.68, 0.78),
			16.0: Color(0.62, 0.68, 0.78),
			17.5: Color(0.8, 0.62, 0.6),
			18.5: Color(0.3, 0.32, 0.6),
			24.0: Color(0.28, 0.32, 0.6),
		}
	)
	p.fog_follows_horizon = true
	return p


# A gradient over the day from {hour: colour}, mixed in OKLab (no grey between two hues).
func _gradient(stops: Dictionary) -> Gradient:
	var g := Gradient.new()
	var hours := stops.keys()
	hours.sort()
	var offsets := PackedFloat32Array()
	var colors := PackedColorArray()
	for h: float in hours:
		offsets.append(h / 24.0)
		colors.append(stops[h])
	g.offsets = offsets
	g.colors = colors
	g.interpolation_color_space = Gradient.GRADIENT_COLOR_SPACE_OKLAB
	return g


# A curve over the day from {hour: value}, straight between points.
func _curve(points: Dictionary) -> Curve:
	var c := Curve.new()
	var top := 1.0
	for h: float in points:
		top = maxf(top, points[h])
	c.max_value = top
	for h: float in points:
		c.add_point(Vector2(h / 24.0, points[h]), 0.0, 0.0, Curve.TANGENT_LINEAR, Curve.TANGENT_LINEAR)
	return c


func _darker(stops: Dictionary, amount: float) -> Dictionary:
	var out := {}
	for h: float in stops:
		var c: Color = stops[h]
		out[h] = Color(c.r * amount, c.g * amount, c.b * amount, c.a)
	return out
