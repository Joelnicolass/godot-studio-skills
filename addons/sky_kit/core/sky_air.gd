@tool
class_name SkyAir
extends RefCounted
## The light of a body after it crossed the air, as pure functions: the colour and the strength a
## sun light should have for its height in the sky, and the light the air itself sends, from the same
## air as SkyAtmosphere (Rayleigh, Mie and ozone, Earth's by default; shaders/sky_air.gdshaderinc
## is the shader's copy). A SkyDayCycle with no palette colours its lights with it: white at noon,
## orange low, gone below the horizon. A SkyComposer works out the sky's light on the clouds with it.

const PLANET_KM := 6360.0
const AIR_KM := 60.0
const RAYLEIGH := Vector3(5.802e-3, 13.558e-3, 33.1e-3)
const MIE := 3.996e-3
const MIE_EXTINCTION := 4.44e-3
const OZONE := Vector3(0.650e-3, 1.881e-3, 0.085e-3)
const RAYLEIGH_KM := 8.0
const HAZE_KM := 1.2
const STEPS := 24


## What reaches the ground of a light from `toward` (a direction, up is +Y): linear, per channel,
## 1 untouched. Below the horizon it fades to 0 over a few degrees. `air`, `haze` and `ozone` scale
## the air as SkyAtmosphere's air_density, haze_density and ozone do.
static func through(toward: Vector3, air := 1.0, haze := 1.0, ozone := 1.0) -> Color:
	var dir := toward.normalized()
	var origin := Vector3(0.0, PLANET_KM + 0.002, 0.0)
	# Soft below the horizon (as the sky's own shadow), so a setting sun fades instead of going out.
	var lit := smoothstep(-0.06, 0.01, dir.y)
	if lit <= 0.0:
		return Color(0.0, 0.0, 0.0)
	var ray := Vector3(dir.x, maxf(dir.y, 0.0), dir.z).normalized()
	var top := PLANET_KM + AIR_KM
	var b := origin.dot(ray)
	var far := -b + sqrt(maxf(b * b - (origin.length_squared() - top * top), 0.0))
	var depth := Vector3.ZERO
	var t := 0.0
	for i in STEPS:
		var a := float(i + 1) / STEPS
		var next := far * a * a
		var height := (origin + ray * (0.5 * (t + next))).length() - PLANET_KM
		var ds := next - t
		depth += (
			Vector3(exp(-height / RAYLEIGH_KM), exp(-height / HAZE_KM), maxf(0.0, 1.0 - absf(height - 25.0) / 15.0))
			* ds
		)
		t = next
	var tau := RAYLEIGH * air * depth.x + Vector3.ONE * MIE_EXTINCTION * haze * depth.y + OZONE * ozone * depth.z
	return Color(exp(-tau.x) * lit, exp(-tau.y) * lit, exp(-tau.z) * lit)


## The colour a light from `toward` should have (sRGB, as a light's colour is set) and the energy
## it keeps (its brightest channel), from [method through].
static func light(toward: Vector3, air := 1.0, haze := 1.0, ozone := 1.0) -> Dictionary:
	var linear := through(toward, air, haze, ozone)
	var peak := maxf(linear.r, maxf(linear.g, linear.b))
	if peak <= 0.0:
		return {"color": Color(1.0, 1.0, 1.0), "energy": 0.0}
	var tint := Color(linear.r / peak, linear.g / peak, linear.b / peak)
	return {"color": tint.linear_to_srgb(), "energy": peak}


## How much of a light gets through the air from `point` (km from the planet's centre) toward `dir`
## (unit), per channel: the planet's shadow is 0, soft over a few km. `rayleigh`, `mie` and `ozone`
## are the air's own (per km at the ground: RAYLEIGH, MIE, OZONE times a tint and a density), `haze_km`
## how high the haze reaches. As skykit_air_through().
static func transmit(
	point: Vector3, dir: Vector3, rayleigh: Vector3, mie: Vector3, ozone: Vector3, haze_km: float, steps: int
) -> Vector3:
	var along := point.dot(dir)
	var closest := sqrt(maxf(point.length_squared() - along * along, 0.0)) if along < 0.0 else point.length()
	var lit := smoothstep(-2.0, 6.0, closest - PLANET_KM)
	if lit <= 0.0:
		return Vector3.ZERO
	var top := PLANET_KM + AIR_KM
	var far := -along + sqrt(maxf(along * along - (point.length_squared() - top * top), 0.0))
	var depth := Vector3.ZERO
	var t := 0.0
	for i in steps:
		var a := float(i + 1) / steps
		var next := far * a * a
		depth += _density((point + dir * (0.5 * (t + next))).length() - PLANET_KM, haze_km) * (next - t)
		t = next
	var tau := rayleigh * depth.x + mie * (MIE_EXTINCTION / MIE) * depth.y + ozone * depth.z
	return Vector3(exp(-tau.x), exp(-tau.y), exp(-tau.z)) * lit


## The light the air sends toward the eye along `dir` (unit, up is +Y) from a light coming from
## `light_dir`, per unit of the light before the air, linear: the sky's colour that way. `altitude_km`
## how high the eye is; `forward` how much the haze sends the light on (the glow around the sun),
## `multi` the light that scatters more than once. As skykit_air_scatter().
static func scatter(
	dir: Vector3,
	light_dir: Vector3,
	altitude_km: float,
	rayleigh: Vector3,
	mie: Vector3,
	ozone: Vector3,
	haze_km: float,
	forward: float,
	multi: float,
	steps: int,
	light_steps: int,
) -> Vector3:
	var origin := Vector3(0.0, PLANET_KM + maxf(altitude_km, 0.001), 0.0)
	var air := _sphere(origin, dir, PLANET_KM + AIR_KM)
	if air.y <= 0.0:
		return Vector3.ZERO
	var start := maxf(air.x, 0.0)
	var end := air.y
	var ground := _sphere(origin, dir, PLANET_KM)
	if ground.x > 0.0:
		end = minf(end, ground.x)
	var length := end - start
	var to_eye := Vector3.ONE
	var sum_r := Vector3.ZERO
	var sum_m := Vector3.ZERO
	var t := start
	for i in steps:
		var a := float(i + 1) / steps
		var next := start + length * a * a
		var ds := next - t
		var p := origin + dir * (t + 0.5 * ds)
		t = next
		var density := _density(p.length() - PLANET_KM, haze_km)
		var extinction := rayleigh * density.x + mie * (MIE_EXTINCTION / MIE) * density.y + ozone * density.z
		var through := Vector3(exp(-extinction.x * ds), exp(-extinction.y * ds), exp(-extinction.z * ds))
		var kept := to_eye * (Vector3.ONE - through) / extinction.max(Vector3.ONE * 1e-7)
		var light := transmit(p, light_dir, rayleigh, mie, ozone, haze_km, light_steps) * kept
		sum_r += light * density.x
		sum_m += light * density.y
		to_eye *= through
	var mu := dir.dot(light_dir)
	var phase_r := 3.0 / (16.0 * PI) * (1.0 + mu * mu)
	var g := clampf(forward, 0.0, 0.98)
	var phase_m := (
		3.0
		/ (8.0 * PI)
		* ((1.0 - g * g) * (1.0 + mu * mu))
		/ ((2.0 + g * g) * pow(maxf(1.0 + g * g - 2.0 * g * mu, 1e-4), 1.5))
	)
	var single := sum_r * rayleigh * phase_r + sum_m * mie * phase_m
	var filled := (sum_r * rayleigh + sum_m * mie) * (0.25 / PI) * multi
	return single + filled


# The air's density at a height (km): Rayleigh, Mie, ozone.
static func _density(height_km: float, haze_km: float) -> Vector3:
	return Vector3(
		exp(-height_km / RAYLEIGH_KM),
		exp(-height_km / maxf(haze_km, 0.05)),
		maxf(0.0, 1.0 - absf(height_km - 25.0) / 15.0)
	)


# Where a ray enters and leaves a sphere around the planet's centre (x > y: it misses).
static func _sphere(origin: Vector3, dir: Vector3, radius: float) -> Vector2:
	var b := origin.dot(dir)
	var d := b * b - (origin.length_squared() - radius * radius)
	if d < 0.0:
		return Vector2(1e9, -1e9)
	d = sqrt(d)
	return Vector2(-b - d, -b + d)
