// GrassKit's wind, for any shader: the grass reads it, and so can the ground (bands of light
// crossing it), trees' leaves or particles, all with the same gusts. Include it with
//   #include "res://addons/grass_kit/field/grass_wind.gdshaderinc"
// The values are global uniforms a GrassWind writes every frame (a GrassField3D or a GrassWindTicker
// ticks it). Trees and plants sway with it through wind/grass_sway.gdshaderinc.
//
// A shader that moves its vertices with this wind has to name TIME in its own vertex():
//   float now = TIME;
// That is how Godot knows that the mesh moves, and works out where it was a frame ago. Without it, TAA,
// FSR 2 and MetalFX leave a trail behind the leaves.

// x, y: where the wind blows to on the ground (x, z), normalised. z: its strength (0 calm, 1 a
// storm). w: the size of a band of wind (m).
global uniform vec4 grasskit_wind;
// How far the wind has carried its pattern so far (m): it moves on its own, with no jump when the
// direction or the speed changes.
global uniform vec2 grasskit_wind_offset;
// The wind's clock (s), frozen with the GrassWind's time_override.
global uniform float grasskit_wind_time;
// How the wind runs between one frame and the next. x, y: where its pattern goes (m/s). z: the TIME
// when the ones above were written. w: how long TIME takes to start over (s); 0: the wind stands still.
global uniform vec4 grasskit_wind_flow;
// A seamless noise: the shape of the bands.
global uniform sampler2D grasskit_wind_noise;
// A wave that runs over the ground (GrassWind.show_wave()). x, y: its middle (x, z). z: how far from it the crest was
// when it was written (m). w: how fast it goes (m/s).
global uniform vec4 grasskit_wave;
// x: how high it lifts what it passes under (m); 0: no wave. y: how wide it is (m). z: how far it leans a thing out
// of its way, per metre of height.
global uniform vec4 grasskit_wave_shape;

// The time from when the wind was written (s): 0 in the frame that is drawn, and less while Godot works
// out where things were a frame ago.
float grasskit_wind_since() {
	if (grasskit_wind_flow.w <= 0.0) {
		return 0.0;
	}
	float since = TIME - grasskit_wind_flow.z;
	return since - round(since / grasskit_wind_flow.w) * grasskit_wind_flow.w;
}

// The wind's clock (s): what a beat in the wind counts with.
float grasskit_wind_clock() {
	return grasskit_wind_time + grasskit_wind_since();
}

// How far the wave moves, in the world, a point `above` metres over the ground point `xz`: up with the crest, leaning out
// ahead of it and back behind it.
vec3 grasskit_wave_offset(vec2 xz, float above) {
	if (grasskit_wave_shape.x <= 0.0) {
		return vec3(0.0);
	}
	vec2 away = xz - grasskit_wave.xy;
	float far = max(length(away), 0.1);
	float from_crest = (far - grasskit_wave.z - grasskit_wave.w * grasskit_wind_since()) / grasskit_wave_shape.y;
	float crest = exp(-from_crest * from_crest);
	vec2 aside = away / far * clamp(from_crest, -1.5, 1.5) * crest * grasskit_wave_shape.z * max(above, 0.0);
	return vec3(aside.x, crest * grasskit_wave_shape.x, aside.y);
}

// The wind's wave at a ground point (x, z), 0..1: bands of wind crossing the ground. The noise is
// read twice, at unrelated sizes and turns, so its tile never shows.
float grasskit_wind_wave(vec2 xz) {
	vec2 p = xz - grasskit_wind_offset - grasskit_wind_flow.xy * grasskit_wind_since();
	float size = max(grasskit_wind.w, 0.01);
	float a = textureLod(grasskit_wind_noise, fract(p / size), 0.0).r;
	vec2 turned = vec2(p.x * 0.8 - p.y * 0.6, p.x * 0.6 + p.y * 0.8) / (size * 2.37);
	float b = textureLod(grasskit_wind_noise, fract(turned + 0.37), 0.0).r;
	return clamp(a * 0.65 + b * 0.35, 0.0, 1.0);
}

// The gust at a ground point, 0..1: the wave's crests.
float grasskit_wind_gust(vec2 xz) {
	return smoothstep(0.45, 0.8, grasskit_wind_wave(xz));
}

// The push of a gust that was already read (grasskit_wind_gust).
vec2 grasskit_wind_push_of(float gust) {
	return grasskit_wind.xy * grasskit_wind.z * (0.35 + gust * 1.1);
}

// The wind's push on the ground plane at a point (x, z): a steady breeze plus the gusts, times the
// strength.
vec2 grasskit_wind_push(vec2 xz) {
	return grasskit_wind_push_of(grasskit_wind_gust(xz));
}
