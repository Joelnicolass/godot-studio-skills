// HairKit's hair cards: each card's texture paints many strands, their edge dithered or cut (solid to
// the depth buffer and the shadows, no sorting, in every renderer), lit as Kajiya-Kay: two sheens
// along the strands, a soft wrap, a glow from behind. See hair_cards_body.gdshaderinc for its
// settings, and hair_cards_soft for a soft edge blended over what is behind.
shader_type spatial;
render_mode cull_disabled, depth_draw_opaque;

#include "res://addons/hair_kit/shaders/hair_cards_body.gdshaderinc"
