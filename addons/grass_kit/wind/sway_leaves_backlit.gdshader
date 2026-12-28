shader_type spatial;
render_mode cull_disabled, specular_disabled;

// sway_leaves.gdshader with the light of real leaves (grass_leaf_light.gdshaderinc): they glow with
// the light behind them (`leaf_through`), the ones that look up get more of the sky (`leaf_sky`), and
// the lit side of the crown ends sooner than with the light wrapped around it. Made for a crown baked
// in its mesh («Bake crown»). It has every uniform of sway_leaves.gdshader: put it in the material in
// its place. `roughness` does nothing here. Compatibility, Mobile and Forward+.

#define LEAF_LIGHT
#include "res://addons/grass_kit/wind/sway_leaves_body.gdshaderinc"
