shader_type canvas_item;
render_mode blend_disabled;

uniform sampler2D source_image : filter_nearest, repeat_disable;

const vec3 LUMA_WEIGHTS = vec3(0.2126, 0.7152, 0.0722);
const float BINOMIAL[5] = { 1.0, 4.0, 6.0, 4.0, 1.0 };
const float BINOMIAL_SUM = 16.0;
const int KERNEL_RADIUS = 2;

#include "res://addons/pbr_material_generator/shaders/wrap.gdshaderinc"

float luma_at(ivec2 pixel, ivec2 size) {
	return dot(texelFetch(source_image, wrapped(pixel, size), 0).rgb, LUMA_WEIGHTS);
}

void fragment() {
	ivec2 size = textureSize(source_image, 0);
	ivec2 pixel = ivec2(UV * vec2(size));
	float sum = 0.0;
	for (int y = -KERNEL_RADIUS; y <= KERNEL_RADIUS; y++) {
		for (int x = -KERNEL_RADIUS; x <= KERNEL_RADIUS; x++) {
			float weight = BINOMIAL[x + KERNEL_RADIUS] * BINOMIAL[y + KERNEL_RADIUS];
			sum += weight * luma_at(pixel + ivec2(x, y), size);
		}
	}
	float value = sum / (BINOMIAL_SUM * BINOMIAL_SUM);
	COLOR = vec4(vec3(value), 1.0);
}
