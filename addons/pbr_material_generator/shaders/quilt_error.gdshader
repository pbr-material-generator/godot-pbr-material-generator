shader_type canvas_item;
render_mode blend_disabled;

uniform sampler2D source_image : filter_nearest, repeat_disable;
uniform sampler2D translations : filter_nearest, repeat_disable;
uniform sampler2D origins : filter_nearest, repeat_disable;
uniform ivec2 output_size;
uniform int patch_size;
uniform int overlap;
uniform int candidate_rows;

vec3 placed(ivec2 at) {
	ivec2 shift = ivec2(round(texelFetch(translations, at, 0).rg));
	return texelFetch(source_image, at + shift, 0).rgb;
}

void fragment() {
	ivec2 pixel = ivec2(UV * vec2(output_size));
	int patch_index = pixel.y / candidate_rows;
	ivec2 candidate = ivec2(pixel.x, pixel.y - patch_index * candidate_rows);
	vec4 patch_data = texelFetch(origins, ivec2(patch_index, 0), 0);
	ivec2 origin = ivec2(round(patch_data.rg));
	bool left = patch_data.b > 0.5;
	bool top = patch_data.a > 0.5;
	float total = 0.0;
	float count = 0.0;
	if (left) {
		for (int v = 0; v < patch_size; v++) {
			for (int u = 0; u < overlap; u++) {
				vec3 difference = placed(origin + ivec2(u, v)) - texelFetch(source_image, candidate + ivec2(u, v), 0).rgb;
				total += dot(difference, difference);
			}
		}
		count += float(patch_size * overlap);
	}
	if (top) {
		int first = left ? overlap : 0;
		for (int v = 0; v < overlap; v++) {
			for (int u = first; u < patch_size; u++) {
				vec3 difference = placed(origin + ivec2(u, v)) - texelFetch(source_image, candidate + ivec2(u, v), 0).rgb;
				total += dot(difference, difference);
			}
		}
		count += float((patch_size - first) * overlap);
	}
	COLOR = vec4(count > 0.0 ? total / count : 0.0, 0.0, 0.0, 1.0);
}
