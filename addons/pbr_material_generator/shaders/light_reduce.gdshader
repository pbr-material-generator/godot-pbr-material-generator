shader_type canvas_item;
render_mode blend_disabled;

#include "res://addons/pbr_material_generator/shaders/color_space.gdshaderinc"

uniform sampler2D source_image : filter_nearest, repeat_disable;
uniform ivec2 target_size = ivec2(1, 1);

void fragment() {
	ivec2 source_size = textureSize(source_image, 0);
	ivec2 cell = ivec2(UV * vec2(target_size));
	ivec2 first = cell * source_size / target_size;
	ivec2 end = max((cell + 1) * source_size / target_size, first + 1);
	float sum = 0.0;
	for (int y = first.y; y < end.y; y++) {
		for (int x = first.x; x < end.x; x++) {
			vec3 albedo = clamp(texelFetch(source_image, ivec2(x, y), 0).rgb, 0.0, 1.0);
			sum += dot(srgb_to_linear(albedo), LUMINANCE_WEIGHTS);
		}
	}
	ivec2 span = end - first;
	COLOR = vec4(vec3(sum / float(span.x * span.y)), 1.0);
}
