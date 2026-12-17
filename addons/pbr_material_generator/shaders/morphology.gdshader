shader_type canvas_item;
render_mode blend_disabled;

uniform sampler2D source_image : filter_nearest, repeat_disable;
uniform int radius = 0;
uniform ivec2 axis = ivec2(1, 0);
uniform bool dilate = false;
uniform bool make_mask = false;
uniform float threshold = 0.5;
uniform float edge_softness = 0.05;

#include "res://addons/pbr_material_generator/shaders/wrap.gdshaderinc"

float value_at(ivec2 pixel, ivec2 size) {
	return texelFetch(source_image, wrapped(pixel, size), 0).r;
}

void fragment() {
	ivec2 size = textureSize(source_image, 0);
	ivec2 pixel = ivec2(UV * vec2(size));
	float result;
	if (make_mask) {
		result = 1.0 - smoothstep(threshold - edge_softness, threshold + edge_softness, value_at(pixel, size));
	} else {
		result = value_at(pixel, size);
		int axis_length = axis.x != 0 ? size.x : size.y;
		int reach = min(radius, axis_length / 2);
		for (int offset = 1; offset <= reach; offset++) {
			float ahead = value_at(pixel + axis * offset, size);
			float behind = value_at(pixel - axis * offset, size);
			result = dilate ? max(result, max(ahead, behind)) : min(result, min(ahead, behind));
		}
	}
	COLOR = vec4(vec3(result), 1.0);
}
