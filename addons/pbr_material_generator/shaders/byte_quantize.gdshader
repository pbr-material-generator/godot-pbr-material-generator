shader_type canvas_item;
render_mode blend_disabled;

uniform sampler2D source_image : filter_nearest, repeat_disable;

void fragment() {
	ivec2 size = textureSize(source_image, 0);
	COLOR = vec4(texelFetch(source_image, ivec2(UV * vec2(size)), 0).rgb, 1.0);
}
