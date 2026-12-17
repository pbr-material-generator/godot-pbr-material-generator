shader_type canvas_item;
render_mode blend_disabled;

uniform sampler2D source_image : filter_nearest, repeat_disable;
uniform sampler2D prepared_image : filter_nearest, repeat_disable;
uniform sampler2D mean_image : filter_nearest, repeat_disable;
uniform float roughness = 0.6;
uniform float roughness_strength = 2.0;
uniform float occlusion_strength = 2.0;
uniform float metallic = 0.0;

void fragment() {
	ivec2 size = textureSize(source_image, 0);
	ivec2 pixel = ivec2(UV * vec2(size));
	float deviation = sqrt(max(texelFetch(source_image, pixel, 0).r, 0.0));
	float cavity = texelFetch(mean_image, pixel, 0).b - texelFetch(prepared_image, pixel, 0).b;
	float occlusion = 1.0 - occlusion_strength * max(cavity, 0.0);
	float rough = roughness + roughness_strength * deviation;
	COLOR = clamp(vec4(occlusion, rough, metallic, 1.0), 0.0, 1.0);
}
