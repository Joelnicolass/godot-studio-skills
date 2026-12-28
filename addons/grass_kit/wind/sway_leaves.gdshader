shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, specular_disabled;

// Leaves, petals, maize and tufts that move in GrassKit's wind (grass_sway.gdshaderinc: bend,
// wobble, branches, flutter): cards cut out of a texture's alpha, both sides drawn (Godot lights the
// back of a card with its normal turned), the light wrapping around them. Optional: the texture
// repainted with two colours by its brightness (`recolor`), so a pack's plants sit in one palette.
// The vertex colour darkens the inner parts (`ao_strength`), each model gets its own shade from where
// it stands, and a passing gust can lighten them (`gust_lighten`), so the gusts read as bright bands
// rolling over the crowns. A tree's
// crown of cards can be lit as one volume (grass_crown.gdshaderinc: GrassKit's «Fit crown» measures
// it; `crown_soften`, `crown_inner`, `crown_outer`), or clump by clump, from normals baked in its
// mesh («Bake crown»; `crown_baked`). The colours are mixed and shaded in linear
// (grass_color.gdshaderinc), so they look the same in every renderer. No uniform per instance
// (Compatibility, WebGL 2). The body is in sway_leaves_body.gdshaderinc; sway_leaves_backlit.gdshader
// is the same with the light that goes through the leaves.

#include "res://addons/grass_kit/wind/sway_leaves_body.gdshaderinc"
