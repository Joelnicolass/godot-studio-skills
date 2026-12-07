// SkyKit's global shader uniforms (core/sky_globals.gd writes them; Project Settings > Shader
// Globals declares them when the plugin is enabled). Any shader can include this to read the sky's
// time, sun and moon. Colours are linear in every renderer.

#ifndef SKYKIT_GLOBALS
#define SKYKIT_GLOBALS

// Seconds, advanced by a SkyComposer.
global uniform float skykit_time;
// Where the sky is seen from, in metres (xyz; a SkyComposer writes its camera's place): a global, so a
// moving camera does not render the sky's reflections again (POSITION would). w: unused.
#define SKYKIT_CAMERA
global uniform vec4 skykit_camera;
// xyz: toward the sun. w: its light's energy.
global uniform vec4 skykit_sun;
// rgb: the sun's light colour. w: its light's angular size in radians (0: none set).
global uniform vec4 skykit_sun_color;
// xyz: toward the moon. w: its light's energy.
global uniform vec4 skykit_moon;
// rgb: the moon's light colour. w: its light's angular size in radians.
global uniform vec4 skykit_moon_color;
// x: the hour (0 to 24). y: the moon's phase (0 new, 0.5 full).
global uniform vec4 skykit_day;
// xyz: the sky's pole, the axis the stars turn around. w: how far they turned (radians).
global uniform vec4 skykit_pole;
// The day palette's sky colours (a SkyDayCycle writes them); a of the glow is its strength.
global uniform vec4 skykit_day_top;
global uniform vec4 skykit_day_horizon;
global uniform vec4 skykit_day_ground;
global uniform vec4 skykit_day_glow;
// xy: how far the wind carried the clouds, in metres along world X and Z. zw: the wind, m/s.
global uniform vec4 skykit_wind;
// How far the clouds have changed shape (a SkyComposer's cloud_evolution times its seconds): at 1 a
// cloud becomes another in about two minutes (sky_deck.gdshaderinc).
global uniform float skykit_evolution;
// The cloud deck that casts shadows (a SkyComposer writes the first cloud layer's): x its height
// in metres (0: none), y how big a cloud is in metres, z its cover 0 to 1 (negative, -1 - its cover:
// moved by the weather), w how soft its edges are.
global uniform vec4 skykit_deck;
// More of the deck: x how fast it drifts with the wind (1: as fast), y its pattern, z how stretched
// along the wind (1: round), w how much its cover changes from place to place (0 to 1).
global uniform vec4 skykit_deck_shape;
// The air (a SkyComposer works it out from the sky's background when the sun moves), linear light as
// the sky shows it: rgb the air's colour toward the horizon, where far clouds fade to; w how much of
// a light the air takes per metre (the Environment's exponential fog's density; 0: none).
global uniform vec4 skykit_air;
// rgb: the sky's light from above, on a surface facing up (a cloud's shaded side). w: unused.
global uniform vec4 skykit_air_light;
// rgb: the sun's light before the air (the clouds take it at their own height). w: how much the sky
// brightens as the sun goes down (SkyAtmosphere's adapt; 1: none).
global uniform vec4 skykit_sun_space;
// The cloud cover map: a grey noise that tiles, its values spread evenly (each grey covers as much of
// it as any other), 8 texels per cloud. Every cloud deck reads where its clouds are from it
// (sky_deck.gdshaderinc). SkyKit's is textures/cloud_cover.png (skykit_lab/tools/make_noise.gd);
// Project Settings > Shader Globals can point it at another.
global uniform sampler2D skykit_cover_map : filter_linear_mipmap, repeat_enable;
// Blue noise: 64 x 64 greys that tile, each range of values spread evenly without clumps (void and
// cluster, R. Ulichney, "The void-and-cluster method for dither array generation", 1993). What a
// march starts each pixel's steps with: a fine, even grain where white noise leaves
// blotches. SkyKit's is textures/blue_noise.png.
global uniform sampler2D skykit_blue_noise : filter_nearest, repeat_enable;

// The blue noise at a pixel (FRAGCOORD.xy), 0 to 1.
float skykit_blue_noise_at(vec2 pixel) {
	return textureLod(skykit_blue_noise, pixel / 64.0, 0.0).r + 0.5 / 256.0;
}
// The weather (a SkyWeather writes it): x the cloud cover 0 to 1 (0.5, with no SkyWeather: every
// deck as it is set), y the storm 0 to 1. zw: unused.
global uniform vec4 skykit_weather;
// xyz: toward the last lightning, its length 1 + its distance in km. w: how bright its flash is now
// (0: none).
global uniform vec4 skykit_flash;
// The cloud shadows on the ground (a SkyCloudShadows writes them): x how dark, 0 to 1; y how far
// they reach in m (0: no limit); z 1 while its pass draws them over everything. w: unused.
global uniform vec4 skykit_shadows;

#endif
