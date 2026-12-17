const float SRGB_LINEAR_SEGMENT_END = 0.04045;
const float LINEAR_SEGMENT_END = 0.0031308;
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

vec3 linear_to_srgb(vec3 value) {
	vec3 low = value * LINEAR_SEGMENT_SLOPE;
	vec3 high = GAMMA_SCALE * pow(max(value, vec3(0.0)), vec3(1.0 / GAMMA_EXPONENT)) - GAMMA_OFFSET;
	return mix(high, low, lessThanEqual(value, vec3(LINEAR_SEGMENT_END)));
}
