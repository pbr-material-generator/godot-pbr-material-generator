const float HEX_SQRT3 = 1.7320508;
const float HEX_LUMA_CONTRAST = 0.6;
const float HEX_BLEND_EXPONENT = 7.0;
const float HEX_WEIGHT_EPSILON = 1e-6;

void hex_triangle_grid(vec2 grid, out vec3 weights, out ivec2 v1, out ivec2 v2, out ivec2 v3) {
	vec2 scaled = grid * 2.0 * HEX_SQRT3;
	vec2 skewed = vec2(scaled.x - 0.57735027 * scaled.y, 1.15470054 * scaled.y);
	ivec2 base = ivec2(floor(skewed));
	vec3 t = vec3(fract(skewed), 0.0);
	t.z = 1.0 - t.x - t.y;
	float s = step(0.0, -t.z);
	float s2 = 2.0 * s - 1.0;
	weights = vec3(-t.z * s2, s - t.y * s2, s - t.x * s2);
	int si = int(s);
	v1 = base + ivec2(si, si);
	v2 = base + ivec2(si, 1 - si);
	v3 = base + ivec2(1 - si, si);
}

vec2 hex_vertex_center(ivec2 vertex) {
	vec2 v = vec2(vertex);
	return vec2(v.x + 0.5 * v.y, 0.8660254 * v.y) / (2.0 * HEX_SQRT3);
}

uint hex_hash(uint x) {
	x ^= x >> 16u;
	x *= 2146121005u;
	x ^= x >> 15u;
	x *= 2221713035u;
	x ^= x >> 16u;
	return x;
}

vec3 hex_cell_random(ivec2 vertex, int cell_seed) {
	uint h1 = hex_hash((uint(vertex.x) * 2654435761u) ^ hex_hash((uint(vertex.y) * 2246822519u) ^ (uint(cell_seed) * 3266489917u)));
	uint h2 = hex_hash(h1);
	uint h3 = hex_hash(h2);
	return vec3(float(h1 >> 8u), float(h2 >> 8u), float(h3 >> 8u)) / 16777216.0;
}

mat2 hex_rotation(float angle) {
	float c = cos(angle);
	float s = sin(angle);
	return mat2(vec2(c, s), vec2(-s, c));
}

void hex_cell(ivec2 vertex, vec2 grid, float cells, float rotation, int cell_seed, out vec2 coord, out mat2 turn) {
	vec3 noise = hex_cell_random(vertex, cell_seed);
	vec2 center = hex_vertex_center(vertex);
	turn = hex_rotation((noise.z * 2.0 - 1.0) * PI * rotation);
	coord = (turn * (grid - center) + center) / cells + noise.xy;
}

vec3 hex_blend_weights(vec3 barycentric, vec3 luma) {
	vec3 contrast = mix(vec3(1.0), luma, HEX_LUMA_CONTRAST);
	vec3 w = contrast * pow(max(barycentric, vec3(0.0)), vec3(HEX_BLEND_EXPONENT)) + HEX_WEIGHT_EPSILON;
	return w / (w.x + w.y + w.z);
}

vec2 hex_rotate_normal_xy(vec2 normal_xy, mat2 turn, bool green_down) {
	vec2 flip = green_down ? vec2(1.0) : vec2(1.0, -1.0);
	return flip * (transpose(turn) * (flip * normal_xy));
}
