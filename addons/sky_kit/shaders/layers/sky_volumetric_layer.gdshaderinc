// SkyVolumetric's lines in a composed sky: the volumetric clouds (sky_volumetric.gdshaderinc) over
// the sky so far, at full resolution, in a lower-resolution pass or in the reflections. With a
// SkyCloudBuffer drawing the same view (sky_cloud_buffer.gdshaderinc), the decks are not marched
// here: the first one laid lays the buffer, which holds them all.

#ifndef SKYKIT_VOLUMETRIC_LAYER
#define SKYKIT_VOLUMETRIC_LAYER

#include "res://addons/sky_kit/shaders/layers/sky_volumetric.gdshaderinc"
#include "res://addons/sky_kit/shaders/sky_cloud_buffer.gdshaderinc"

// A SkyCloudBuffer's clouds over the sky so far, once (the first deck that asks): true where the
// buffer holds them, so the deck is not marched there.
bool skykit_volumetric_lay(inout SkyKit sk) {
	if (sk.cubemap) {
		return false;
	}
	if (sk.clouds_laid) {
		return true;
	}
	vec4 clouds;
	if (!skykit_cloud_buffer_read(sk.dir, skykit_camera.xyz, clouds)) {
		return false;
	}
	sk.color = sk.color * (1.0 - clouds.a) + clouds.rgb;
	sk.clouds_laid = true;
	return true;
}

// One deck over the sky so far (a sky layer at full resolution).
void skykit_volumetric_draw(inout SkyKit sk, sampler3D noise, SkyVolume v) {
	if (sk.cubemap || skykit_volumetric_lay(sk)) {
		return;
	}
	vec4 clouds = skykit_volume_clouds(skykit_camera.xyz, sk.dir, 1e9, skykit_blue_noise_at(sk.pixel), sk.pixel_angle, noise, v);
	sk.color = sk.color * (1.0 - clouds.a) + clouds.rgb;
}

// One deck in the reflections' pass (the radiance cubemap, small and blurred): a few steps, the
// light from one, so an overcast darkens the light the sky sends the world.
void skykit_volumetric_radiance(inout SkyKit sk, sampler3D noise, SkyVolume v) {
	v.steps = min(v.steps, 16);
	v.light_steps = 1;
	vec4 clouds = skykit_volume_clouds(skykit_camera.xyz, sk.dir, 1e9, skykit_blue_noise_at(sk.pixel), max(sk.pixel_angle, 0.01), noise, v);
	sk.color = sk.color * (1.0 - clouds.a) + clouds.rgb;
}

// One deck in front of what a lower-resolution pass holds (nothing while a SkyCloudBuffer holds the
// decks: the full pass lays it, skykit_volumetric_lay).
vec4 skykit_volumetric_over(vec4 sub, SkyKit sk, sampler3D noise, SkyVolume v) {
	vec4 clouds;
	if (skykit_cloud_buffer_read(sk.dir, skykit_camera.xyz, clouds)) {
		return sub;
	}
	clouds = skykit_volume_clouds(skykit_camera.xyz, sk.dir, 1e9, skykit_blue_noise_at(sk.pixel), sk.pixel_angle, noise, v);
	return skykit_volume_under(clouds, sub);
}

#endif
