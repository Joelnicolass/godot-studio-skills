// What the moon and the planets share: a sphere seen far away in the sky, its frame, and a
// direction from an azimuth and an elevation.

#ifndef SKYKIT_BODIES
#define SKYKIT_BODIES

// The right and up of a body seen at `center` (unit): x and y on its disc.
void skykit_body_frame(vec3 center, out vec3 right, out vec3 up) {
	vec3 ref = abs(center.y) < 0.999 ? vec3(0.0, 1.0, 0.0) : vec3(0.0, 0.0, 1.0);
	right = normalize(cross(center, ref));
	up = cross(right, center);
}

// Where `dir` looks on a body's disc of `radius` (radians) at `center`: x and y on the disc (1 at
// its rim). Behind the eye it is far off the disc.
vec2 skykit_body_disc(vec3 dir, vec3 center, vec3 right, vec3 up, float radius) {
	float c = dot(dir, center);
	if (c <= 1e-4) {
		return vec2(1e3);
	}
	return vec2(dot(dir, right), dot(dir, up)) / (c * tan(max(radius, 1e-5)));
}

// The direction `elevation` degrees over the horizon, `azimuth` degrees from -Z toward +X.
vec3 skykit_direction(float azimuth, float elevation) {
	float a = radians(azimuth);
	float e = radians(elevation);
	return vec3(sin(a) * cos(e), sin(e), -cos(a) * cos(e));
}

// How much of a disc covers a pixel at `disc` (smooth over one pixel at its rim).
float skykit_disc_cover(vec2 disc) {
	float r = length(disc);
	float aa = max(fwidth(r) * 1.25, 1e-4);
	return 1.0 - smoothstep(1.0 - aa, 1.0, r);
}

#endif
