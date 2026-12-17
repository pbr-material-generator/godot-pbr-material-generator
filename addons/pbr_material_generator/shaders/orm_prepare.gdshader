shader_type canvas_item;
render_mode blend_disabled;

uniform sampler2D source_image : filter_nearest, repeat_disable;
uniform sampler2D height_image : filter_nearest, repeat_disable;

const float SRGB_LINEAR_SEGMENT_END = 0.04045;
const float LINEAR_SEGMENT_SLOPE = 12.92;
const float GAMMA_OFFSET = 0.055;
const float GAMMA_SCALE = 1.055;
const float GAMMA_EXPONENT = 2.4;
const vec3 LUMINANCE_WEIGHTS = vec3(0.2126, 0.7152, 0.0722);

vec3 srgb_to_linear(vec3 encoded) {
	vec3 low = encoded / LINEAR_SEGMENT_SLOPE;
	vec3 high = pow((encoded + GAMMA_OFFSET) / GAMMA_SCALE, vec3(GAMMA_EXPONENT));
	return mix(high, low, lessThanEqual(encoded, vec3(SRGB_LINEAR_SEGMENT_END)));
}

void fragment() {
	ivec2 size = textureSize(source_image, 0);
	ivec2 pixel = ivec2(UV * vec2(size));
	vec3 albedo = clamp(texelFetch(source_image, pixel, 0).rgb, 0.0, 1.0);
	float luminance = dot(srgb_to_linear(albedo), LUMINANCE_WEIGHTS);
	float height = texelFetch(height_image, pixel, 0).r;
	COLOR = vec4(luminance, 0.0, height, 1.0);
}
