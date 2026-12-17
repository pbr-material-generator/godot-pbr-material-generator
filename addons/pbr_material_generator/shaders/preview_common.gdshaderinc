uniform sampler2D albedo_map : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D normal_map : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D orm_map : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform vec2 uv_scale = vec2(1.0);
uniform sampler2D height_map : hint_default_black, filter_linear_mipmap, repeat_enable;
uniform float relief_depth = 0.0;
uniform float height_lod = 0.0;
uniform float normal_slope_scale = 1.0;

uniform vec3 light_direction = vec3(0.0, 0.0, 1.0);
uniform vec3 light_color : source_color = vec3(1.0);
uniform float light_energy = 3.0;
uniform float ambient_energy = 0.1;

uniform float exposure = 1.0;
uniform int tonemapper = 2;
uniform bool apply_gamma = true;
uniform bool renderer_handles_srgb = true;

const float SRGB_LINEAR_SEGMENT_END = 0.04045;
const float LINEAR_SEGMENT_END = 0.0031308;
const float LINEAR_SEGMENT_SLOPE = 12.92;
const float GAMMA_OFFSET = 0.055;
const float GAMMA_SCALE = 1.055;
const float GAMMA_EXPONENT = 2.4;
const float DIELECTRIC_F0 = 0.04;
const float EPSILON = 1e-4;
const float HEIGHT_MIDDLE = 0.5;

struct Surface {
	vec3 albedo;
	vec3 normal;
	float occlusion;
	float roughness;
	float metallic;
};

vec3 linear_to_srgb(vec3 value) {
	vec3 low = value * LINEAR_SEGMENT_SLOPE;
	vec3 high = GAMMA_SCALE * pow(value, vec3(1.0 / GAMMA_EXPONENT)) - GAMMA_OFFSET;
	return mix(high, low, lessThanEqual(value, vec3(LINEAR_SEGMENT_END)));
}

vec3 srgb_to_linear(vec3 encoded) {
	vec3 low = encoded / LINEAR_SEGMENT_SLOPE;
	vec3 high = pow((encoded + GAMMA_OFFSET) / GAMMA_SCALE, vec3(GAMMA_EXPONENT));
	return mix(high, low, lessThanEqual(encoded, vec3(SRGB_LINEAR_SEGMENT_END)));
}

Surface read_surface(vec2 uv, vec3 normal, vec3 tangent, vec3 binormal) {
	Surface surface;
	vec2 at = uv * uv_scale;
	surface.albedo = texture(albedo_map, at).rgb;
	if (!renderer_handles_srgb) {
		surface.albedo = srgb_to_linear(surface.albedo);
	}
	vec3 tangent_normal = texture(normal_map, at).rgb * 2.0 - 1.0;
	tangent_normal.xy *= normal_slope_scale;
	surface.normal = normalize(tangent * tangent_normal.x + binormal * tangent_normal.y + normal * tangent_normal.z);
	vec3 orm = texture(orm_map, at).rgb;
	surface.occlusion = orm.r;
	surface.roughness = orm.g;
	surface.metallic = orm.b;
	return surface;
}

vec3 displaced(vec3 vertex, vec3 normal, vec2 uv) {
	float height = textureLod(height_map, uv * uv_scale, height_lod).r;
	return vertex + normal * (height - HEIGHT_MIDDLE) * relief_depth;
}

vec3 view_light_direction(mat4 view_matrix) {
	return normalize((view_matrix * vec4(light_direction, 0.0)).xyz);
}

vec3 ambient(Surface surface) {
	return ambient_energy * surface.albedo * surface.occlusion * (1.0 - surface.metallic);
}

vec3 tonemap(vec3 radiance) {
	vec3 x = max(radiance * exposure, vec3(0.0));
	if (tonemapper == 1) {
		return x / (1.0 + x);
	}
	if (tonemapper == 2) {
		return clamp((x * (2.51 * x + 0.03)) / (x * (2.43 * x + 0.59) + 0.14), 0.0, 1.0);
	}
	return min(x, vec3(1.0));
}

vec3 to_display(vec3 radiance) {
	vec3 shown = tonemap(radiance);
	if (apply_gamma) {
		shown = linear_to_srgb(shown);
	}
	return renderer_handles_srgb ? srgb_to_linear(shown) : shown;
}
