shader_type canvas_item;
render_mode blend_disabled;

uniform sampler2D source_image : filter_nearest, repeat_disable;
uniform ivec2 direction = ivec2(1, 0);
uniform float sigma_pixels = 1.0;
uniform bool mirror_edges = false;

const float SIGMAS_COVERED = 3.0;

ivec2 wrapped(ivec2 at, ivec2 size) {
	return (at + size * (1 + abs(at) / size)) % size;
}

ivec2 mirror(ivec2 at, ivec2 size) {
	ivec2 period = 2 * size;
	ivec2 folded = max(at, -at - 1) % period;
	return min(folded, period - 1 - folded);
}

void fragment() {
	ivec2 size = textureSize(source_image, 0);
	ivec2 pixel = ivec2(UV * vec2(size));
	float sigma = max(sigma_pixels, 0.001);
	int radius = int(ceil(SIGMAS_COVERED * sigma));
	vec4 sum = vec4(0.0);
	float weight_sum = 0.0;
	for (int offset = -radius; offset <= radius; offset++) {
		float weight = exp(-0.5 * float(offset * offset) / (sigma * sigma));
		ivec2 at = pixel + direction * offset;
		ivec2 source_pixel = mirror_edges ? mirror(at, size) : wrapped(at, size);
		sum += weight * texelFetch(source_image, source_pixel, 0);
		weight_sum += weight;
	}
	COLOR = sum / weight_sum;
}
