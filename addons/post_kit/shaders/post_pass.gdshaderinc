// The body of PostKit's three full-screen passes. All include every effect's file, so their shaders
// (post.gdshader, post_blur.gdshader, post_shade.gdshader, post_shade_lit.gdshader) have the same
// uniforms and a look holds the numbers of all of them. In the order they are drawn:
//
// The shade pass (POSTKIT_SHADE) only darkens, first among the transparent things: ambient occlusion
// and contact shadows, as a factor (ALBEDO 0, ALPHA = 1 - the light it keeps), which blends the same
// in every renderer. Its own quad can skip pixels by their stencil value (PostStack.shade_skip_stencil)
// and be lit by the sun (POSTKIT_LIT), so light() reads the sun's shadow and light at each pixel.
//
// The blur pass (POSTKIT_BLUR) replaces the picture where it moves or blurs it: the shockwaves' bend
// (rings, lens pulse), the depth of field and the speed blur. It reads the screen copy, which Godot
// takes after the opaque scene and before every transparent thing, so it is drawn right after the
// shade pass and the transparent things (mist, particles, glass) are drawn over it, sharp. Where it
// replaces the picture the shade does not show (the copy was taken before it).
//
// The main pass (post.gdshader) is drawn last: what a lens does over everything, transparent things
// included. It darkens the corners (vignette), adds light (god rays, glare) and adds the colour
// fringes' difference from the copy over what is there. It reads the copy too, so it skips what the
// blur pass replaced. Full-screen passes do not chain in Godot (they all read the same copy), so the
// effects of each pass are in one shader.


#ifndef POSTKIT_SHADE
// Keeps the fringes' ratio finite where a channel is dark (in the screen's units: where a fringe
// darkens a channel to black, at most this much light is left).
const float POSTKIT_SUBTRACT_EPSILON = 0.004;
#endif

#include "res://addons/post_kit/shaders/post_screen.gdshaderinc"
#include "res://addons/post_kit/shaders/post_feed.gdshaderinc"
#include "res://addons/post_kit/shaders/post_display.gdshaderinc"
#include "res://addons/post_kit/shaders/post_shockwave.gdshaderinc"
#include "res://addons/post_kit/shaders/post_lens.gdshaderinc"
#include "res://addons/post_kit/shaders/post_dof.gdshaderinc"
#include "res://addons/post_kit/shaders/post_speed_blur.gdshaderinc"
#include "res://addons/post_kit/shaders/post_ao.gdshaderinc"
#include "res://addons/post_kit/shaders/post_sun.gdshaderinc"
#include "res://addons/post_kit/shaders/post_contact.gdshaderinc"
#include "res://addons/post_kit/shaders/post_god_rays.gdshaderinc"
#include "res://addons/post_kit/shaders/post_glare.gdshaderinc"

void vertex() {
	// The quad (2 x 2) covers the whole screen, whatever the camera.
	POSITION = vec4(VERTEX.xy, 0.5, 1.0);
}

#ifdef POSTKIT_SHADE

#ifdef POSTKIT_LIT
// What fragment() hands to light(): toward the sun (view space), the occlusion, the contact shadow
// and how bright the pixel is.
varying vec3 postkit_lit_sun;
varying float postkit_lit_occlusion;
varying float postkit_lit_contact;
varying float postkit_lit_under;
#endif

// The light a pixel keeps (0..1): the sun's share s of it loses the contact shadow (and the occlusion
// times ao_light_affect), the rest loses the occlusion.
float postkit_shade_keep(float occlusion, float contact, float s) {
	float sun = s * (1.0 - contact) * (1.0 - ao_light_affect * occlusion);
	return sun + (1.0 - s) * (1.0 - occlusion);
}

void fragment() {
	vec2 px = 1.0 / VIEWPORT_SIZE;
	float noise = postkit_noise(FRAGCOORD.xy);
	// Derivatives taken here, outside any branch.
	float raw = postkit_raw_depth(SCREEN_UV);
	bool sky = postkit_is_sky(raw);
	vec3 p = postkit_view_pos(SCREEN_UV, raw, INV_PROJECTION_MATRIX);
	// The way to the camera (an orthogonal camera, PROJECTION_MATRIX[3][3] = 1, looks along -z).
	vec3 to_eye = PROJECTION_MATRIX[3][3] == 1.0 ? vec3(0.0, 0.0, 1.0) : -p;
	vec3 n = normalize(cross(dFdx(p), dFdy(p)));
	n = dot(n, to_eye) < 0.0 ? -n : n;

	float occlusion = sky ? 0.0 : postkit_ao(SCREEN_UV, px, p, n, noise, PROJECTION_MATRIX, INV_PROJECTION_MATRIX);
	vec3 sun_v = postkit_sun_view(VIEW_MATRIX);
	bool sun = !sky && dot(sun_v, sun_v) > 0.5;
	float contact = 0.0;
	if (sun && (contact_on || occlusion > 0.0)) {
		// A sharper normal from depth, for the march and for the sun's light on the pixel (and a
		// noise of its own, so the steps do not line up with the occlusion's taps).
		n = postkit_normal(SCREEN_UV, px, p, to_eye, INV_PROJECTION_MATRIX);
		if (contact_on) {
			float jitter = postkit_noise(FRAGCOORD.xy + vec2(37.0, 17.0));
			contact = postkit_contact(p, n, to_eye, sun_v, px, jitter, PROJECTION_MATRIX, INV_PROJECTION_MATRIX);
		}
	}
	bool shades = occlusion > 0.0 || contact > 0.0;
	ALBEDO = vec3(0.0);

#ifdef POSTKIT_LIT
	// Lit at the pixel's own place and facing, so light() gets the sun's shadow there. ALBEDO is 0 and
	// light() writes no light, so the pass adds none (also through other lights, ambient or decals'
	// albedo). With no sun light() never runs: the occlusion takes all of the light.
	LIGHT_VERTEX = p;
	NORMAL = n;
	postkit_lit_sun = sun_v;
	postkit_lit_occlusion = occlusion;
	postkit_lit_contact = contact;
	postkit_lit_under = shades && sun ? postkit_luma(texture(postkit_screen, SCREEN_UV).rgb) : 0.0;
	ALPHA = occlusion;
#else
	float s = 0.0;
	if (shades && sun) {
		// The sun's share guessed from how bright the pixel is (no sun's shadow to read here).
		s = postkit_sunlit_guess(texture(postkit_screen, SCREEN_UV).rgb, n, sun_v);
	}
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	// Compatibility's screen holds display colour: a linear factor is close to its 1 / 2.2 power there.
	// The sun's own pass adds its part on the screen, so each part keeps its own factor.
	float keep = pow(max(postkit_shade_keep(occlusion, contact, s), 0.0), 1.0 / 2.2);
	if (sun_own_pass) {
		float sun_keep = (1.0 - contact) * (1.0 - ao_light_affect * occlusion);
		keep = s * pow(max(sun_keep, 0.0), 1.0 / 2.2) + (1.0 - s) * pow(1.0 - occlusion, 1.0 / 2.2);
	}
	ALPHA = 1.0 - keep;
#else
	ALPHA = 1.0 - postkit_shade_keep(occlusion, contact, s);
#endif
#endif
}

#ifdef POSTKIT_LIT
void light() {
	// Only the sun (the directional light along sun_direction; 0.999 leaves room for Mobile's half
	// floats), and only where something shades.
	bool shades = postkit_lit_occlusion > 0.0 || postkit_lit_contact > 0.0;
	if (LIGHT_IS_DIRECTIONAL && shades && dot(LIGHT, postkit_lit_sun) > 0.999) {
		float s = postkit_sun_share(LIGHT_COLOR, ATTENUATION, dot(NORMAL, LIGHT), postkit_lit_under);
		ALPHA = 1.0 - postkit_shade_keep(postkit_lit_occlusion, postkit_lit_contact, s);
	}
}
#endif

#else

// Where the picture at screen_uv is read from as the shockwaves bend it (the lens pulse and the rings
// move it), and the bend for the colour fringes. 1 where it moves by a visible part of a pixel (the
// blur pass replaces it there), else 0.
float postkit_bend(vec2 screen_uv, vec2 px, vec2 aspect, out vec2 uv, out vec2 bend) {
	uv = postkit_shockwave_uv(screen_uv, aspect, bend);
	return step(0.25, length((uv - screen_uv) / px));
}

// The picture at uv with the colour fringes (the lens's and the bend's).
vec3 postkit_sharp(vec2 uv, vec2 px, vec2 bend) {
	vec2 split = postkit_split(uv, px, bend);
	return vec3(
		texture(postkit_screen, uv + split).r,
		texture(postkit_screen, uv).g,
		texture(postkit_screen, uv - split).b
	);
}

// The share of the picture the blur pass replaces at uv, with no screen taps: the bend (bend_w), the
// depth of field, the speed blur. The same as the w of postkit_blurred().
float postkit_blur_weight(vec2 uv, vec2 px, vec2 aspect, float depth_m, float bend_w) {
	return max(max(bend_w, postkit_dof_weight(uv, px, depth_m)), postkit_speed_blur_weight(uv, aspect));
}

// What the blur pass draws at uv: sharp blurred by the depth of field and the speed blur. w: the share
// of the picture it replaces with it.
vec3 postkit_blurred(
		vec2 uv, vec2 px, vec2 aspect, float depth_m, float noise, mat4 inv_projection, vec3 sharp, float bend_w,
		out float w) {
	float dof_w;
	vec3 blurred = postkit_dof(uv, px, depth_m, noise, inv_projection, dof_w);
	vec3 color = mix(sharp, blurred, dof_w);
	float speed_w;
	color = postkit_speed_blur(uv, aspect, color, noise, speed_w);
	w = max(max(bend_w, dof_w), speed_w);
	return color;
}

#ifdef POSTKIT_BLUR

void fragment() {
	vec2 px = 1.0 / VIEWPORT_SIZE;
	vec2 aspect = vec2(px.y / px.x, 1.0);

	// The depth of field reads the picture where it really is.
	float raw = postkit_raw_depth(SCREEN_UV);
	vec3 p = postkit_view_pos(SCREEN_UV, raw, INV_PROJECTION_MATRIX);
	float depth_m = postkit_is_sky(raw) ? 1e6 : -p.z;

	vec2 uv;
	vec2 bend;
	float bend_w = postkit_bend(SCREEN_UV, px, aspect, uv, bend);
	// Where nothing is replaced (most of the screen with a ring or at speed), the screen is not read.
	ALBEDO = vec3(0.0);
	ALPHA = 0.0;
	if (postkit_blur_weight(uv, px, aspect, depth_m, bend_w) > 0.0) {
		float noise = postkit_noise(FRAGCOORD.xy);
		float w;
		vec3 color = postkit_blurred(
				uv, px, aspect, depth_m, noise, INV_PROJECTION_MATRIX, postkit_sharp(uv, px, bend), bend_w, w);
		// w: the share of the picture replaced with color; the rest (the opaque scene, the shade)
		// stays. out = under * (1 - ALPHA) + ALBEDO = (1 - w) * under + w * color.
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
		// Compatibility tonemaps and encodes what the pass writes, and its screen is already tonemapped
		// (post_display.gdshaderinc): what is written is solved back through the tonemapper.
		ALBEDO = w > 0.0 ? postkit_albedo_for(color * w) : vec3(0.0);
#else
		ALBEDO = color * w;
#endif
		ALPHA = w;
	}
}

#else

void fragment() {
	vec2 px = 1.0 / VIEWPORT_SIZE;
	vec2 aspect = vec2(px.y / px.x, 1.0);
	float noise = postkit_noise(FRAGCOORD.xy);

	// The depth effects read the picture where it really is.
	float raw = postkit_raw_depth(SCREEN_UV);
	bool sky = postkit_is_sky(raw);
	vec3 p = postkit_view_pos(SCREEN_UV, raw, INV_PROJECTION_MATRIX);
	float depth_m = sky ? 1e6 : -p.z;

	// The bending effects move where the picture is read from. w: the share the blur pass replaced
	// (as it computes it, without its taps): it stays as it is here, the transparent things drawn
	// over it included. Elsewhere colour fringes, and a bend under a visible part of a pixel, add their
	// difference over what is there.
	vec2 uv;
	vec2 bend;
	float bend_w = postkit_bend(SCREEN_UV, px, aspect, uv, bend);
	vec3 sharp = postkit_sharp(uv, px, bend);
	float w = postkit_blur_weight(uv, px, aspect, depth_m, bend_w);

	float keep = postkit_vignette(SCREEN_UV, aspect);
	// The glare spreads its taps across its arms by the same kind of noise, on the pixel's
	// coordinates swapped, so it does not follow the noise along them.
	float spread = postkit_noise(FRAGCOORD.yx);
	vec3 added = postkit_god_rays(SCREEN_UV, aspect.x, depth_m, sky, noise) + postkit_glare(uv, px, noise, spread);
	// x: the picture over the copy (sharp, the copy itself where the blur pass replaced it). It goes
	// as its difference from the copy where the picture is (straight) over what is there, the blur
	// pass, the shade and the transparent things included: out = x + b * (under - straight).
	// Premultiplied alpha subtracts only by taking a share of what is there, so where x is darker than
	// straight in a channel, b drops to their ratio (what is there shows a little less, only there).
	// With no fringes and no bend, b = 1: out = under.
	vec3 straight = texture(postkit_screen, SCREEN_UV).rgb;
	vec3 x = mix(sharp, straight, w);
	vec3 ratio = (x + POSTKIT_SUBTRACT_EPSILON) / (straight + POSTKIT_SUBTRACT_EPSILON);
	float b = clamp(min(ratio.r, min(ratio.g, ratio.b)), 0.0, 1.0);

#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	// Compatibility tonemaps and encodes what the pass writes, and its screen is already tonemapped
	// (post_display.gdshaderinc). The light is added in linear over what is there; the darkening is a
	// linear factor brought to the screen's colour (close to its 1 / 2.2 power, so it can blend with
	// what was drawn after the copy of the screen); what is written is solved back through the
	// tonemapper.
	float keep_screen = pow(max(keep, 0.0), 1.0 / 2.2);
	vec3 source = max(x - b * straight, vec3(0.0)) * keep_screen;
	if (dot(added, added) > 0.0) {
		// The light goes over the picture as it is there: where the blur pass replaced it, its blur
		// (rebuilt here, only where light is added), not the sharp copy.
		vec3 lit = x;
		if (w > 0.0) {
			float blur_w;
			vec3 color = postkit_blurred(uv, px, aspect, depth_m, noise, INV_PROJECTION_MATRIX, sharp, bend_w, blur_w);
			lit = mix(sharp, color, w);
		}
		vec3 base = postkit_screen_to_linear(lit) * keep;
		source += max(postkit_linear_to_screen(base + added) - postkit_linear_to_screen(base), vec3(0.0));
	}
	ALBEDO = dot(source, source) > 0.0 ? postkit_albedo_for(source) : vec3(0.0);
	ALPHA = 1.0 - b * keep_screen;
#else
	// out = under * (1 - ALPHA) + ALBEDO: (x + b * (under - straight)) * keep + added.
	ALBEDO = max(x - b * straight, vec3(0.0)) * keep + added;
	ALPHA = 1.0 - b * keep;
#endif
}

#endif

#endif
