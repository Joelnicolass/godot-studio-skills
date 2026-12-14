// What PostStack writes into its copies of the look every frame or when its preset changes: which
// effects run, the live shockwaves, where the sun is (in the world and on the screen) and the
// vanishing point, how fast the view moves. A look's file leaves them at their defaults; nothing here
// is a look.

#ifndef POSTKIT_FEED
#define POSTKIT_FEED

// As PostWaves.RING_COUNT.
const int POSTKIT_RINGS = 4;

group_uniforms written_by_post_stack;
// Which effects run (PostStack's preset and set_effect()): ambient occlusion and contact shadows in
// the shade pass; the depth of field, the speed blur and the shockwaves' bend in the blur pass; the
// rest in the main pass, which also reads the blur pass's switches to skip what it replaced.
uniform bool dof_on = true;
uniform bool speed_blur_on = true;
uniform bool glare_on = true;
uniform bool shockwaves_on = true;
uniform bool rays_on = true;
uniform bool ao_on = true;
uniform bool lens_on = true;
uniform bool contact_on = true;
// The live rings: center (UV), radius and bend (both in screen heights). As many as POSTKIT_RINGS.
uniform vec4 rings[4];
// Barrel bend of the whole picture now (the kicks' lens pulse).
uniform float lens_pulse = 0.0;
// The kicks' colour fringes toward the edges now, in pixels at 1080 lines.
uniform float kick_fringe_px = 0.0;
// The sun on the screen: UV (xy, may be off the screen) and how visible its shafts are (z, 0..1:
// 0 when it is behind the camera or far off the screen).
uniform vec3 sun_screen = vec3(0.5, -0.2, 0.0);
// Toward the sun, in the world (a unit vector; zero while no sun shines: none set, hidden or dark).
uniform vec3 sun_direction = vec3(0.0);
// How much light the sun gives a white surface facing it, in the scene's linear light (its colour's
// luma times its energy, as Godot lights a material; 0 while it does not shine).
uniform float sun_light = 0.0;
// Whether the sun's light is added in a pass of its own, on the screen's display values (Compatibility
// draws a light with shadows so, in sRGB): its share of a pixel is judged there.
uniform bool sun_own_pass = false;
// The shafts' colour now, linear (the sun's light colour times PostStack.rays_tint and rays_scale).
uniform vec3 rays_color = vec3(0.0);
// How strong the speed blur is now (0..1, PostStack.speed_amount).
uniform float speed_blur = 0.0;
// Where the view is heading on the screen (UV): the speed blur's streaks point at it.
uniform vec2 vanishing_point = vec2(0.5, 0.5);
// How Compatibility shows the scene (post_display.gdshaderinc), from the Environment and the
// viewport; unused in Forward+ and Mobile. The tonemapper the scene applies (as
// Environment.ToneMapper; -1 when glow, SSAO, adjustments, a canvas background or 3D scaling apply
// it after the scene), its parameters as Godot computes them, and the exposure.
uniform int display_tonemapper = 0;
uniform vec4 display_params = vec4(0.0);
uniform float display_exposure = 1.0;
// The most light the screen keeps, in every renderer: 0 when it keeps any (Forward+, HDR 2D),
// 1 for Compatibility's screen when it holds display colour or a light capped at 1, 2 for Mobile
// without HDR 2D. Glare tests against it (post_glare.gdshaderinc).
uniform float display_cap = 0.0;
group_uniforms;

#endif
