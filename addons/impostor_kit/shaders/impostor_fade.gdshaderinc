// How a model and its impostor take over from each other: around `from_m` both are drawn, each one on the pixels that the
// other leaves. In the shader of a real model:
//
//   uniform float impostor_from_m = 1e6;
//   uniform float impostor_fade_m = 5.0;
//   #include "res://addons/impostor_kit/shaders/impostor_fade.gdshaderinc"
//   varying flat float away;
//   void vertex() {
//       away = distance(MAIN_CAM_INV_VIEW_MATRIX[3].xyz, MODEL_MATRIX[3].xyz);
//   }
//   void fragment() {
//       if (is_impostor_pixel(away, impostor_from_m, impostor_fade_m, FRAGCOORD.xy)) {
//           discard;
//       }
//   }
//
// `ImpostorSet.hide_far()` writes those two values. These are the same steps and the same pattern as the Distance Fade of
// StandardMaterial3D with Object Dither: that is why any StandardMaterial3D fits too, without a shader of its own.

// From 0 to 1, different in each pixel.
float impostor_noise(vec2 pixel) {
	return fract(52.9829189 * fract(dot(pixel, vec2(0.06711056, 0.00583715))));
}

// How much of the model is left at `away_m`: 1 near, 0 far.
float impostor_model_left(float away_m, float from_m, float fade_m) {
	return clamp(smoothstep(from_m + fade_m * 0.5, from_m - fade_m * 0.5, away_m), 0.0, 1.0);
}

// Whether this pixel is of the impostor. The model draws the rest. Always false while the photos are taken.
bool is_impostor_pixel(float away_m, float from_m, float fade_m, vec2 pixel) {
#ifdef IMPOSTOR_SHOT
	return false;
#else
	float left = impostor_model_left(away_m, from_m, fade_m);
	return left < 0.001 || left < impostor_noise(pixel);
#endif
}
