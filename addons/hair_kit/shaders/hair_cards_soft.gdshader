// hair_cards with a soft edge, blended over what is behind instead of dithered: for a fringe, the
// lashes, the brows, the few cards that are seen up close against the skin. Blended cards are sorted
// by mesh, not by card: keep them few, on a mesh of their own, over the dithered hair.
shader_type spatial;
render_mode cull_disabled, depth_prepass_alpha;

#define HAIR_SOFT
#include "res://addons/hair_kit/shaders/hair_cards_body.gdshaderinc"
