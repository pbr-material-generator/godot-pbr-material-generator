shader_type canvas_item;
render_mode blend_disabled;

uniform sampler2D source_image : filter_nearest, repeat_disable;
uniform sampler2D level_1 : filter_nearest, repeat_disable;
uniform sampler2D level_2 : filter_nearest, repeat_disable;
uniform sampler2D level_3 : filter_nearest, repeat_disable;
uniform sampler2D level_4 : filter_nearest, repeat_disable;
uniform vec4 band_weights = vec4(1.0);
uniform bool stretch = true;
uniform float range_low = 0.0;
uniform float range_high = 1.0;
uniform float contrast = 1.0;
uniform bool invert = false;

const vec3 LUMA_WEIGHTS = vec3(0.2126, 0.7152, 0.0722);
const float MID_GREY = 0.5;

#include "res://addons/pbr_material_generator/shaders/wrap.gdshaderinc"

float luma_at(sampler2D image, ivec2 pixel, ivec2 size) {
	return dot(texelFetch(image, wrapped(pixel, size), 0).rgb, LUMA_WEIGHTS);
}

vec4 bspline_weights(float t) {
	float t2 = t * t;
	float t3 = t2 * t;
	return vec4(
			1.0 - 3.0 * t + 3.0 * t2 - t3,
			4.0 - 6.0 * t2 + 3.0 * t3,
			1.0 + 3.0 * t + 3.0 * t2 - 3.0 * t3,
			t3) / 6.0;
}

float level_at(sampler2D image, vec2 uv) {
	ivec2 size = textureSize(image, 0);
	vec2 position = uv * vec2(size) - 0.5;
	vec2 base = floor(position);
	vec4 weights_x = bspline_weights(position.x - base.x);
	vec4 weights_y = bspline_weights(position.y - base.y);
	float sum = 0.0;
	for (int y = 0; y < 4; y++) {
		for (int x = 0; x < 4; x++) {
			sum += weights_x[x] * weights_y[y] * luma_at(image, ivec2(base) + ivec2(x - 1, y - 1), size);
		}
	}
	return sum;
}

void fragment() {
	ivec2 size = textureSize(source_image, 0);
	float brightness = luma_at(source_image, ivec2(UV * vec2(size)), size);
	float first = level_at(level_1, UV);
	float second = level_at(level_2, UV);
	float third = level_at(level_3, UV);
	float fourth = level_at(level_4, UV);
	vec4 bands = vec4(brightness - first, first - second, second - third, third - fourth);
	float height = dot(bands, band_weights);
	if (stretch) {
		float range = range_high - range_low;
		height = range > 0.0 ? (height - range_low) / range : MID_GREY;
		height = clamp((height - MID_GREY) * contrast + MID_GREY, 0.0, 1.0);
		if (invert) {
			height = 1.0 - height;
		}
	}
	COLOR = vec4(vec3(height), 1.0);
}
