// What a camera's lens does at the edges of the picture: a vignette (the corners a little darker)
// and steady colour fringes (chromatic aberration) that grow toward the edges. The kicks' fringes
// (post_feed.gdshaderinc) add to these while a shockwave plays.

group_uniforms lens;
// How much darker the corners get (0 = none, 1 = black).
uniform float vignette_strength : hint_range(0.0, 1.0, 0.01) = 0.3;
// Where the darkening starts, from the middle (0) to the corners (1).
uniform float vignette_start : hint_range(0.0, 1.0, 0.01) = 0.45;
// Where it is full, from the middle to the corners (past 1 it never quite is).
uniform float vignette_end : hint_range(0.0, 2.0, 0.01) = 1.1;
// Colour fringes at the edges, always, in pixels at 1080 lines (0 = none).
uniform float fringe_px : hint_range(0.0, 20.0, 0.1) = 0.0;
group_uniforms;

// 0..1: the light the vignette keeps at uv (1 in the middle).
float postkit_vignette(vec2 uv, vec2 aspect) {
	if (!lens_on || vignette_strength <= 0.0) {
		return 1.0;
	}
	vec2 corner = vec2(aspect.x, 1.0) * 0.5;
	float r = length((uv - 0.5) * vec2(aspect.x, 1.0)) / length(corner);
	return 1.0 - vignette_strength * smoothstep(vignette_start, max(vignette_end, vignette_start + 0.01), r);
}

// How far each colour channel moves at uv (red by +split, blue by -split): the lens's fringes, the
// kicks' fringes and the rings' split (bend times ring_chroma).
vec2 postkit_split(vec2 uv, vec2 px, vec2 bend) {
	float fringe = (lens_on ? fringe_px : 0.0) + (shockwaves_on ? kick_fringe_px : 0.0);
	vec2 split = (uv - 0.5) * 2.0 * fringe / (px.y * 1080.0) * px;
	return shockwaves_on ? split + bend * ring_chroma : split;
}
