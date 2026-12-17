uniform sampler2D albedo_lut : repeat_disable, filter_linear;
uniform sampler2D orm_lut : repeat_disable, filter_linear;
uniform vec3 albedo_mean = vec3(0.0);
uniform vec3 albedo_axis_x = vec3(1.0, 0.0, 0.0);
uniform vec3 albedo_axis_y = vec3(0.0, 1.0, 0.0);
uniform vec3 albedo_axis_z = vec3(0.0, 0.0, 1.0);
uniform float max_anisotropy = 4.0;

float histogram_lod(sampler2D image, vec2 dx, vec2 dy) {
	vec2 texels = vec2(textureSize(image, 0));
	float a = length(dx * texels);
	float b = length(dy * texels);
	float footprint = max(min(a, b), max(a, b) / max(max_anisotropy, 1.0));
	return max(log2(max(footprint, 1e-6)), 0.0);
}

vec3 histogram_blend(vec3 g1, vec3 g2, vec3 g3, vec3 w) {
	return (w.x * (g1 - 0.5) + w.y * (g2 - 0.5) + w.z * (g3 - 0.5)) * inversesqrt(dot(w, w)) + 0.5;
}

vec4 histogram_lut(sampler2D lut, float g, float lod) {
	vec2 size = vec2(textureSize(lut, 0));
	float x = (clamp(g, 0.0, 1.0) * (size.x - 1.0) + 0.5) / size.x;
	float y = (clamp(lod, 0.0, size.y - 1.0) + 0.5) / size.y;
	return textureLod(lut, vec2(x, y), 0.0);
}

vec3 histogram_albedo(vec3 g1, vec3 g2, vec3 g3, vec3 w, float lod) {
	vec3 g = histogram_blend(g1, g2, g3, w);
	vec3 p = vec3(histogram_lut(albedo_lut, g.x, lod).r, histogram_lut(albedo_lut, g.y, lod).g, histogram_lut(albedo_lut, g.z, lod).b);
	vec3 albedo = clamp(albedo_mean + p.x * albedo_axis_x + p.y * albedo_axis_y + p.z * albedo_axis_z, 0.0, 1.0);
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	albedo = mix(albedo * 12.92, 1.055 * pow(albedo, vec3(1.0 / 2.4)) - 0.055, step(vec3(0.0031308), albedo));
#endif
	return albedo;
}

vec3 histogram_orm(vec3 g1, vec3 g2, vec3 g3, vec3 w, float lod) {
	vec3 g = histogram_blend(g1, g2, g3, w);
	return clamp(vec3(histogram_lut(orm_lut, g.x, lod).r, histogram_lut(orm_lut, g.y, lod).g, histogram_lut(orm_lut, g.z, lod).b), 0.0, 1.0);
}
