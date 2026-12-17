shader_type canvas_item;
render_mode blend_disabled;

#include "res://addons/pbr_material_generator/shaders/color_space.gdshaderinc"

uniform sampler2D source_image : filter_nearest, repeat_disable;
uniform sampler2D local_light : filter_linear, repeat_disable;
uniform vec3 linear_terms = vec3(0.0);
uniform vec3 quadratic_terms = vec3(0.0);
uniform vec3 cross_terms = vec3(0.0);
uniform vec2 log_range = vec2(0.0);
uniform float light_mean = 1.0;
uniform float strength = 1.0;
uniform float max_gain = 4.0;
uniform float min_light = 0.0001;
uniform float prior_weight = 0.001;

void fragment() {
	ivec2 size = textureSize(source_image, 0);
	ivec2 pixel = ivec2(UV * vec2(size));
	vec2 uv = (vec2(pixel) + 0.5) / vec2(size);
	vec2 c = uv - 0.5;
	vec2 c2 = c * c;
	float log_global = linear_terms.x + linear_terms.y * c.x + linear_terms.z * c.y
			+ quadratic_terms.x * c2.x + quadratic_terms.y * c2.y + quadratic_terms.z * c.x * c.y
			+ cross_terms.x * c.x * c2.y + cross_terms.y * c2.x * c.y + cross_terms.z * c2.x * c2.y;
	log_global = clamp(log_global, log_range.x, log_range.y);
	vec2 blurred = texture(local_light, uv).rg;
	float light = exp(log_global) * (blurred.r + prior_weight) / (blurred.g + prior_weight);
	float gain = clamp(pow(light_mean / max(light, min_light), strength), 1.0 / max_gain, max_gain);
	vec4 albedo = texelFetch(source_image, pixel, 0);
	vec3 color = srgb_to_linear(clamp(albedo.rgb, 0.0, 1.0)) * gain;
	COLOR = vec4(linear_to_srgb(clamp(color, 0.0, 1.0)), albedo.a);
}
