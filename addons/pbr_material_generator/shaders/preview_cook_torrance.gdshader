shader_type spatial;
render_mode unshaded, cull_back;

#include "res://addons/pbr_material_generator/shaders/preview_common.gdshaderinc"

vec3 cook_torrance(Surface surface, vec3 l, vec3 v) {
	vec3 n = surface.normal;
	float n_dot_l = max(dot(n, l), 0.0);
	float n_dot_v = max(dot(n, v), EPSILON);
	vec3 h = normalize(l + v);
	float n_dot_h = max(dot(n, h), 0.0);
	float v_dot_h = max(dot(v, h), 0.0);

	float a = surface.roughness * surface.roughness;
	float a2 = a * a;
	float d_denominator = n_dot_h * n_dot_h * (a2 - 1.0) + 1.0;
	float distribution = a2 / (PI * d_denominator * d_denominator);

	float k = (surface.roughness + 1.0) * (surface.roughness + 1.0) / 8.0;
	float geometry = n_dot_l / (n_dot_l * (1.0 - k) + k) * n_dot_v / (n_dot_v * (1.0 - k) + k);

	vec3 f0 = mix(vec3(DIELECTRIC_F0), surface.albedo, surface.metallic);
	vec3 fresnel = f0 + (1.0 - f0) * pow(1.0 - v_dot_h, 5.0);

	vec3 specular = distribution * geometry * fresnel / max(4.0 * n_dot_l * n_dot_v, EPSILON);
	vec3 diffuse = (1.0 - fresnel) * (1.0 - surface.metallic) * surface.albedo / PI;
	return (diffuse + specular) * light_color * light_energy * n_dot_l;
}

void vertex() {
	VERTEX = displaced(VERTEX, NORMAL, UV);
}

void fragment() {
	Surface surface = read_surface(UV, NORMAL, TANGENT, BINORMAL);
	vec3 radiance = cook_torrance(surface, view_light_direction(VIEW_MATRIX), VIEW) + ambient(surface);
	ALBEDO = to_display(radiance);
}
