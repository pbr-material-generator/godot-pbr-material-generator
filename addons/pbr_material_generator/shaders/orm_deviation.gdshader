shader_type canvas_item;
render_mode blend_disabled;

uniform sampler2D source_image : filter_nearest, repeat_disable;
uniform sampler2D mean_image : filter_nearest, repeat_disable;

void fragment() {
	ivec2 size = textureSize(source_image, 0);
	ivec2 pixel = ivec2(UV * vec2(size));
	float deviation = texelFetch(source_image, pixel, 0).r - texelFetch(mean_image, pixel, 0).r;
	COLOR = vec4(deviation * deviation, 0.0, 0.0, 1.0);
}
