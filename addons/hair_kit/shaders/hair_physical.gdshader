// HairKit's physical hair: cards with their edge dithered or cut, coloured by melanin and lit by
// Marschner's three lobes (Karis 2016). See hair_physical_body.gdshaderinc for its settings, and
// hair_physical_soft for a soft edge blended over what is behind.
shader_type spatial;
render_mode cull_disabled, depth_draw_opaque;

#include "res://addons/hair_kit/shaders/hair_physical_body.gdshaderinc"
