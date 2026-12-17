shader_type canvas_item;
render_mode blend_disabled;

uniform sampler2D source_image : filter_nearest, repeat_disable;
uniform sampler2D smooth_image : filter_nearest, repeat_disable;

void fragment() {
	ivec2 size = textureSize(source_image, 0);
	ivec2 pixel = ivec2(UV * vec2(size));
	vec4 albedo = texelFetch(source_image, pixel, 0);
	vec3 periodic = albedo.rgb - texelFetch(smooth_image, pixel, 0).rgb;
	COLOR = vec4(clamp(periodic, 0.0, 1.0), albedo.a);
}
