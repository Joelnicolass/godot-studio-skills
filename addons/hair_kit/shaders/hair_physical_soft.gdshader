// hair_physical with a soft edge, blended over what is behind: for a fringe, the lashes, the brows.
// Blended cards are sorted by mesh, not by card: keep them few, on a mesh of their own.
shader_type spatial;
render_mode cull_disabled, depth_prepass_alpha;

#define HAIR_SOFT
#include "res://addons/hair_kit/shaders/hair_physical_body.gdshaderinc"
