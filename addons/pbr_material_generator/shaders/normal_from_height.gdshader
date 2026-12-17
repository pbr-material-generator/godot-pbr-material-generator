shader_type canvas_item;
render_mode blend_disabled;

uniform sampler2D source_image : filter_nearest, repeat_disable;
uniform float strength = 0.0022;
uniform bool directx = false;

const float SOBEL_NORMALIZER = 8.0;

#include "res://addons/pbr_material_generator/shaders/wrap.gdshaderinc"

float height_at(ivec2 pixel, ivec2 size) {
	return texelFetch(source_image, wrapped(pixel, size), 0).r;
}

void fragment() {
	ivec2 size = textureSize(source_image, 0);
	ivec2 pixel = ivec2(UV * vec2(size));
	float top_left = height_at(pixel + ivec2(-1, -1), size);
	float top = height_at(pixel + ivec2(0, -1), size);
	float top_right = height_at(pixel + ivec2(1, -1), size);
	float left = height_at(pixel + ivec2(-1, 0), size);
	float right = height_at(pixel + ivec2(1, 0), size);
	float bottom_left = height_at(pixel + ivec2(-1, 1), size);
	float bottom = height_at(pixel + ivec2(0, 1), size);
	float bottom_right = height_at(pixel + ivec2(1, 1), size);
	float dh_right = (top_right + 2.0 * right + bottom_right) - (top_left + 2.0 * left + bottom_left);
	float dh_down = (bottom_left + 2.0 * bottom + bottom_right) - (top_left + 2.0 * top + top_right);
	float scale = strength * float(size.x) / SOBEL_NORMALIZER;
	vec3 normal = normalize(vec3(-dh_right * scale, dh_down * scale, 1.0));
	if (directx) {
		normal.y = -normal.y;
	}
	COLOR = vec4(0.5 + 0.5 * normal, 1.0);
}
