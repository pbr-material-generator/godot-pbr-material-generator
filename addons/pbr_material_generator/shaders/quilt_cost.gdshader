shader_type canvas_item;
render_mode blend_disabled;

uniform sampler2D source_image : filter_nearest, repeat_disable;
uniform sampler2D translations : filter_nearest, repeat_disable;
uniform sampler2D origins : filter_nearest, repeat_disable;
uniform sampler2D candidates : filter_nearest, repeat_disable;
uniform ivec2 output_size;
uniform int patch_size;

void fragment() {
	ivec2 pixel = ivec2(UV * vec2(output_size));
	int patch_index = pixel.y / patch_size;
	ivec2 offset = ivec2(pixel.x, pixel.y - patch_index * patch_size);
	ivec2 origin = ivec2(round(texelFetch(origins, ivec2(patch_index, 0), 0).rg));
	ivec2 candidate = ivec2(round(texelFetch(candidates, ivec2(patch_index, 0), 0).rg));
	ivec2 at = origin + offset;
	ivec2 shift = ivec2(round(texelFetch(translations, at, 0).rg));
	vec3 difference = texelFetch(source_image, at + shift, 0).rgb - texelFetch(source_image, candidate + offset, 0).rgb;
	COLOR = vec4(dot(difference, difference), 0.0, 0.0, 1.0);
}
