// How Compatibility (the web's renderer) shows what a spatial shader writes, and the way back, so
// PostKit's pass can rebuild the scene's light from the screen and write a colour that comes out as
// meant. Forward+ and Mobile hold the screen in linear light and keep what a shader writes as it is:
// there every function here gives back what it gets.
//
// Read in Godot 4.7.2's GLES3 renderer (scene.glsl, tonemap_inc.glsl) and measured there: the
// ALBEDO of a spatial shader is decoded from sRGB, multiplied by the exposure, tonemapped (unless
// glow, SSAO, adjustments or 3D scaling move the tonemapper to a pass after the scene) and encoded
// to sRGB. The screen texture holds that same result for the scene, so a pass that writes back what
// it read brightens a tonemapped picture. (With glow GLES3 also scales its 10-bit screen by 0.25,
// the same both ways: measured, a pass writes back what it read without it. A CameraAttributes
// exposure scales the scene's lights, not this.) PostStack
// reads the Environment and the viewport and writes display_* (post_feed.gdshaderinc). The
// tonemappers and their parameters are Godot's (MIT), the inverses are solved from them.

#ifndef POSTKIT_DISPLAY
#define POSTKIT_DISPLAY

#if CURRENT_RENDERER == RENDERER_COMPATIBILITY

const mat3 POSTKIT_ACES_RRT = mat3(
		vec3(0.59719 * 1.8, 0.35458 * 1.8, 0.04823 * 1.8),
		vec3(0.07600 * 1.8, 0.90834 * 1.8, 0.01566 * 1.8),
		vec3(0.02840 * 1.8, 0.13383 * 1.8, 0.83777 * 1.8));
const mat3 POSTKIT_ACES_ODT = mat3(
		vec3(1.60475, -0.53108, -0.07367),
		vec3(-0.10208, 1.10813, -0.00605),
		vec3(-0.00327, -0.07276, 1.07602));
const mat3 POSTKIT_ACES_RRT_INVERSE = mat3(
		vec3(0.980411651, -0.375432043, -0.0494240521),
		vec3(-0.08168214, 0.644584173, -0.0073464776),
		vec3(-0.0201871278, -0.090242465, 0.665985148));
const mat3 POSTKIT_ACES_ODT_INVERSE = mat3(
		vec3(0.643038249, 0.311186752, 0.0457754574),
		vec3(0.0592686904, 0.931436487, 0.00929491568),
		vec3(0.00596190125, 0.0639290157, 0.930118384));
const mat3 POSTKIT_AGX_INSET = mat3(
		vec3(0.544814746488245, 0.140416948464053, 0.0888104196149096),
		vec3(0.373787398372697, 0.754137554567394, 0.178871756420858),
		vec3(0.0813978551390581, 0.105445496968552, 0.732317823964232));
const mat3 POSTKIT_AGX_OUTSET = mat3(
		vec3(1.96488741169489, -0.299313364904742, -0.164352742528393),
		vec3(-0.855988495690215, 1.32639796461980, -0.238183969428088),
		vec3(-0.108898916004672, -0.0270845997150571, 1.40253671195648));
const mat3 POSTKIT_AGX_INSET_INVERSE = mat3(
		vec3(2.11447339, -0.370504268, -0.165931398),
		vec3(-1.02737847, 1.55292618, -0.254715528),
		vec3(-0.0870949247, -0.182421916, 1.42064693));
const mat3 POSTKIT_AGX_OUTSET_INVERSE = mat3(
		vec3(0.570774518, 0.130619007, 0.0890669812),
		vec3(0.377615922, 0.842960637, 0.187404665),
		vec3(0.0516095599, 0.0264203563, 0.723528354));

// GLES3's own sRGB approximations, and their exact inverses (so a round trip changes nothing).
vec3 postkit_gl_encode(vec3 c) {
	return max(vec3(1.055) * pow(max(c, vec3(0.0)), vec3(0.416666667)) - vec3(0.055), vec3(0.0));
}

vec3 postkit_gl_unencode(vec3 y) {
	return pow((max(y, vec3(0.0)) + vec3(0.055)) / 1.055, vec3(2.4));
}

// What GLES3's decode (a cubic) turns into z: Newton steps from the sRGB encode of z.
vec3 postkit_gl_undecode(vec3 z) {
	z = max(z, vec3(0.0));
	vec3 x = max(vec3(1.055) * pow(z, vec3(1.0 / 2.4)) - vec3(0.055), vec3(0.0));
	for (int i = 0; i < 4; i++) {
		vec3 f = x * (x * (x * 0.305306011 + 0.682171111) + 0.012522878) - z;
		vec3 d = x * (x * 0.915918033 + 1.364342222) + 0.012522878;
		x = max(x - f / d, vec3(0.0));
	}
	return x;
}

// The allenwp curve of Godot's AgX, and back.
vec3 postkit_awp_curve(vec3 x) {
	vec3 s = x - 0.18;
	vec3 slope_s = display_params.z * s;
	s = slope_s * (1.0 + s / display_params.w) / (1.0 + slope_s / 0.82) + 0.18;
	vec3 t = pow(max(x, vec3(0.0)), vec3(display_params.x));
	t = t / (t + display_params.y);
	return mix(s, t, lessThan(x, vec3(0.18)));
}

vec3 postkit_awp_uncurve(vec3 v) {
	v = clamp(v, vec3(0.0), vec3(1.0));
	vec3 toe = pow(display_params.y * v / max(vec3(1.0) - v, vec3(1e-6)), vec3(1.0 / display_params.x));
	vec3 u = v - 0.18;
	float k = display_params.z / display_params.w;
	vec3 b = display_params.z * (vec3(1.0) - u / 0.82);
	vec3 shoulder = (-b + sqrt(max(b * b + 4.0 * k * u, vec3(0.0)))) / (2.0 * k) + 0.18;
	return mix(shoulder, toe, lessThan(v, vec3(0.18)));
}

// The scene's tonemapper (linear light in, display light out), as GLES3 applies it.
vec3 postkit_tonemap(vec3 x) {
	if (display_tonemapper <= 0) {
		return x;
	}
	x = max(x, vec3(0.0));
	if (display_tonemapper == 1) {
		vec3 wx = display_params.x * x;
		return (wx + x * x) / (wx + display_params.x);
	} else if (display_tonemapper == 2) {
		vec3 f = (x * (0.88 * x + 0.06) + 0.002) / (x * (0.88 * x + 0.6) + 0.06) - 1.0 / 30.0;
		return f / display_params.x;
	} else if (display_tonemapper == 3) {
		x *= POSTKIT_ACES_RRT;
		vec3 t = (x * (x + 0.0245786) - 0.000090537) / (x * (0.983729 * x + 0.432951) + 0.238081);
		t *= POSTKIT_ACES_ODT;
		return t / display_params.x;
	} else if (display_tonemapper == 4) {
		x = min(vec3(1.0), postkit_awp_curve(POSTKIT_AGX_INSET * x));
		return POSTKIT_AGX_OUTSET * x;
	}
	return x;
}

// The linear light the tonemapper turns into y. A saturated colour read back from an 8- or 10-bit
// screen can have no light that is not negative giving exactly it under ACES and AgX (their matrices
// mix the channels): the light is kept at 0 or over, the closest the scene can have.
vec3 postkit_untonemap(vec3 y) {
	if (display_tonemapper <= 0) {
		return y;
	}
	y = max(y, vec3(0.0));
	if (display_tonemapper == 1) {
		vec3 b = display_params.x * (vec3(1.0) - y);
		return (-b + sqrt(b * b + 4.0 * display_params.x * y)) * 0.5;
	} else if (display_tonemapper == 2) {
		vec3 g = min(y * display_params.x + 1.0 / 30.0, vec3(0.9999));
		vec3 a = 0.88 * (vec3(1.0) - g);
		vec3 b = 0.6 * (vec3(0.1) - g);
		vec3 c = 0.2 * (vec3(0.01) - g * 0.3);
		return max((-b + sqrt(max(b * b - 4.0 * a * c, vec3(0.0)))) / (2.0 * a), vec3(0.0));
	} else if (display_tonemapper == 3) {
		vec3 t = (y * display_params.x) * POSTKIT_ACES_ODT_INVERSE;
		t = min(t, vec3(0.9999 / 0.983729));
		vec3 a = t * 0.983729 - 1.0;
		vec3 b = t * 0.432951 - 0.0245786;
		vec3 c = t * 0.238081 + 0.000090537;
		vec3 x = (-b - sqrt(max(b * b - 4.0 * a * c, vec3(0.0)))) / (2.0 * a);
		return max(x * POSTKIT_ACES_RRT_INVERSE, vec3(0.0));
	} else if (display_tonemapper == 4) {
		vec3 v = postkit_awp_uncurve(POSTKIT_AGX_OUTSET_INVERSE * y);
		return max(POSTKIT_AGX_INSET_INVERSE * v, vec3(0.0));
	}
	return y;
}

#endif

// The scene's linear light from a value of the screen texture.
vec3 postkit_screen_to_linear(vec3 c) {
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	return postkit_untonemap(postkit_gl_unencode(c)) / display_exposure;
#else
	return c;
#endif
}

// What the screen texture holds for the scene's linear light lin.
vec3 postkit_linear_to_screen(vec3 lin) {
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	return postkit_gl_encode(postkit_tonemap(lin * display_exposure));
#else
	return lin;
#endif
}

// The ALBEDO that makes this pass put c into the screen (Compatibility applies the exposure, the
// tonemapper and the encoding to what a spatial shader writes; the others keep it).
vec3 postkit_albedo_for(vec3 c) {
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	return postkit_gl_undecode(postkit_screen_to_linear(c));
#else
	return c;
#endif
}

#endif
