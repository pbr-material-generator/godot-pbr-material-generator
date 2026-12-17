shader_type canvas_item;
render_mode blend_disabled;

uniform sampler2D source_image : filter_nearest, repeat_disable;
uniform float sigma_spatial = 1.5;
uniform float sigma_range = 0.05;

void fragment() {
	ivec2 size = textureSize(source_image, 0);
	ivec2 pixel = ivec2(UV * vec2(size));
	vec4 center = texelFetch(source_image, pixel, 0);
	int radius = int(ceil(2.0 * sigma_spatial));
	float spatial = -0.5 / (sigma_spatial * sigma_spatial);
	float range = -0.5 / (sigma_range * sigma_range);
	vec3 total = vec3(0.0);
	float weights = 0.0;
	for (int y = -radius; y <= radius; y++) {
		for (int x = -radius; x <= radius; x++) {
			ivec2 at = clamp(pixel + ivec2(x, y), ivec2(0), size - 1);
			vec3 color = texelFetch(source_image, at, 0).rgb;
			vec3 difference = color - center.rgb;
			float weight = exp(float(x * x + y * y) * spatial + dot(difference, difference) * range);
			total += color * weight;
			weights += weight;
		}
	}
	COLOR = vec4(total / weights, center.a);
}
