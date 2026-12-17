const float STREAMING_REFERENCE_LOG2 = 12.0;
const float STREAMING_MAX_ANISOTROPY_SQUARED = 256.0;
const float STREAMING_MIN_FOOTPRINT = 1e-12;
const float STREAMING_MIN_WEIGHT = 0.01;
const float STREAMING_UNUSED_LOD = 1e6;

float streaming_lod(vec2 dx, vec2 dy) {
	float a = dot(dx, dx);
	float b = dot(dy, dy);
	float footprint = max(min(a, b), max(a, b) / STREAMING_MAX_ANISOTROPY_SQUARED);
	return 0.5 * log2(max(footprint, STREAMING_MIN_FOOTPRINT)) + STREAMING_REFERENCE_LOG2;
}

float projection_streaming_lod(vec2 dx, vec2 dy, float weight) {
	return weight > STREAMING_MIN_WEIGHT ? streaming_lod(dx, dy) : STREAMING_UNUSED_LOD;
}
