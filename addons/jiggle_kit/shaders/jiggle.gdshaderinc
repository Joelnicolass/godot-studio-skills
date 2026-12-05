// JiggleKit: bends a mesh with a Jiggle3D's lattice, so it wobbles, sags and lags as it moves.
// In a spatial shader:
//   #include "res://addons/jiggle_kit/shaders/jiggle.gdshaderinc"
//   void vertex() {
//   	jiggle_bend(VERTEX, NORMAL, TANGENT, BINORMAL);
//   	...
//   }
// Each vertex moves by the trilinear blend of the eight particles around it; its normal and
// tangents turn with the bend. No vertex goes into one of the Jiggle3D's spheres deeper than it
// sits at rest. The Jiggle3D writes these uniforms on its own copy of the material; at their
// defaults (zero offsets, no spheres) the mesh is drawn exactly as modeled, also in the editor.

// The sizes JiggleLattice uses (MAX_PARTICLES, MAX_PER_AXIS, MAX_SPHERES); a test checks they agree.
const int JIGGLE_MAX_PARTICLES = 64;
const int JIGGLE_MAX_PER_AXIS = 8;
const int JIGGLE_MAX_SPHERES = 4;

group_uniforms jiggle;
uniform mat4 jiggle_mesh_to_lattice = mat4(1.0);
uniform mat4 jiggle_lattice_to_mesh = mat4(1.0);
uniform vec3 jiggle_min = vec3(0.0);
uniform vec3 jiggle_size = vec3(1.0);
uniform ivec3 jiggle_dims = ivec3(2);
// Particle offsets (now minus rest) in lattice space; x runs fastest, then y, then z.
uniform vec3 jiggle_offsets[64];
// Spheres in lattice space: center (xyz) and radius (w).
uniform vec4 jiggle_spheres[4];
uniform int jiggle_sphere_count = 0;
group_uniforms;

// Offset at lattice point p and its derivative (columns: d offset / dx, dy, dz).
vec3 jiggle_offset_at(vec3 p, out mat3 grad) {
	ivec3 dims = clamp(jiggle_dims, ivec3(2), ivec3(JIGGLE_MAX_PER_AXIS));
	int last = JIGGLE_MAX_PARTICLES - 1;
	vec3 cells = vec3(dims - ivec3(1));
	vec3 size = max(jiggle_size, vec3(0.0001));
	vec3 u = clamp((p - jiggle_min) / size, 0.0, 1.0) * cells;
	ivec3 i0 = min(ivec3(floor(u)), dims - ivec3(2));
	vec3 f = u - vec3(i0);
	int sy = dims.x;
	int sz = dims.x * dims.y;
	int b = i0.x + i0.y * sy + i0.z * sz;
	vec3 c000 = jiggle_offsets[min(b, last)];
	vec3 c100 = jiggle_offsets[min(b + 1, last)];
	vec3 c010 = jiggle_offsets[min(b + sy, last)];
	vec3 c110 = jiggle_offsets[min(b + sy + 1, last)];
	vec3 c001 = jiggle_offsets[min(b + sz, last)];
	vec3 c101 = jiggle_offsets[min(b + sz + 1, last)];
	vec3 c011 = jiggle_offsets[min(b + sz + sy, last)];
	vec3 c111 = jiggle_offsets[min(b + sz + sy + 1, last)];
	vec3 c00 = mix(c000, c100, f.x);
	vec3 c10 = mix(c010, c110, f.x);
	vec3 c01 = mix(c001, c101, f.x);
	vec3 c11 = mix(c011, c111, f.x);
	vec3 c0 = mix(c00, c10, f.y);
	vec3 c1 = mix(c01, c11, f.y);
	vec3 dx = mix(mix(c100 - c000, c110 - c010, f.y), mix(c101 - c001, c111 - c011, f.y), f.z);
	vec3 dy = mix(c10 - c00, c11 - c01, f.z);
	vec3 dz = c1 - c0;
	vec3 per = cells / size;
	grad = mat3(dx * per.x, dy * per.y, dz * per.z);
	return mix(c0, c1, f.z);
}

// Bends a vertex (mesh space) and its normal, tangent and binormal with the lattice.
void jiggle_bend(inout vec3 vertex, inout vec3 normal, inout vec3 tangent, inout vec3 binormal) {
	vec3 p = (jiggle_mesh_to_lattice * vec4(vertex, 1.0)).xyz;
	mat3 grad;
	vec3 bent = p + jiggle_offset_at(p, grad);
	for (int s = 0; s < JIGGLE_MAX_SPHERES; s++) {
		if (s >= jiggle_sphere_count) {
			break;
		}
		vec3 center = jiggle_spheres[s].xyz;
		float least = min(length(p - center), jiggle_spheres[s].w);
		vec3 out_dir = bent - center;
		float dist = length(out_dir);
		if (dist < least && dist > 0.0001) {
			bent = center + out_dir * (least / dist);
		}
	}
	mat3 to_lattice = mat3(jiggle_mesh_to_lattice);
	mat3 to_mesh = mat3(jiggle_lattice_to_mesh);
	mat3 bend = mat3(1.0) + grad;
	// Normals turn by the inverse transpose; its cofactor matrix is the same up to a scale, and
	// does not break where the bend squashes to nothing.
	mat3 cofactor = mat3(cross(bend[1], bend[2]), cross(bend[2], bend[0]), cross(bend[0], bend[1]));
	vertex += to_mesh * (bent - p);
	vec3 bent_normal = transpose(to_lattice) * (cofactor * (transpose(to_mesh) * normal));
	vec3 bent_tangent = to_mesh * (bend * (to_lattice * tangent));
	vec3 bent_binormal = to_mesh * (bend * (to_lattice * binormal));
	// A mesh with no tangents, or a bend squashed flat, keeps what it had instead of a NaN.
	normal = dot(bent_normal, bent_normal) > 1e-12 ? normalize(bent_normal) : normal;
	tangent = dot(bent_tangent, bent_tangent) > 1e-12 ? normalize(bent_tangent) : tangent;
	binormal = dot(bent_binormal, bent_binormal) > 1e-12 ? normalize(bent_binormal) : binormal;
}
