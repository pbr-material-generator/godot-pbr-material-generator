shader_type spatial;
render_mode unshaded, cull_back;

#include "res://addons/pbr_material_generator/shaders/preview_common.gdshaderinc"

const float PHONG_EXPONENT_DIVISOR = 4.0;

vec3 phong(Surface surface, vec3 l, vec3 v) {
	vec3 n = surface.normal;
	float n_dot_l = max(dot(n, l), 0.0);
	vec3 r = reflect(-l, n);
	float a = surface.roughness * surface.roughness;
	float shininess = max((2.0 / max(a * a, EPSILON) - 2.0) / PHONG_EXPONENT_DIVISOR, 1.0);
	vec3 f0 = mix(vec3(DIELECTRIC_F0), surface.albedo, surface.metallic);
	vec3 specular = f0 * (shininess + 2.0) / (2.0 * PI) * pow(max(dot(r, v), 0.0), shininess);
	vec3 diffuse = (1.0 - surface.metallic) * surface.albedo / PI;
	return (diffuse + specular) * light_color * light_energy * n_dot_l;
}

void vertex() {
	VERTEX = displaced(VERTEX, NORMAL, UV);
}

void fragment() {
	Surface surface = read_surface(UV, NORMAL, TANGENT, BINORMAL);
	vec3 radiance = phong(surface, view_light_direction(VIEW_MATRIX), VIEW) + ambient(surface);
	ALBEDO = to_display(radiance);
}
