render_mode diffuse_burley;

#include "res://addons/pbr_material_generator/shaders/hex_tiling.gdshaderinc"

const vec3 ANTI_TILING_LUMA = vec3(0.2126, 0.7152, 0.0722);

#ifdef HISTOGRAM_PRESERVING
#include "res://addons/pbr_material_generator/shaders/histogram_blend.gdshaderinc"
uniform sampler2D albedo_texture : hint_default_white, repeat_enable, filter_linear_mipmap_anisotropic;
#else
uniform sampler2D albedo_texture : source_color, hint_default_white, repeat_enable, filter_linear_mipmap_anisotropic;
#endif
uniform sampler2D normal_texture : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D orm_texture : hint_default_white, repeat_enable, filter_linear_mipmap_anisotropic;
uniform float tiles = 1.0;
uniform float tiles_per_metre = 1.0;
uniform float cells = 1.0;
uniform float rotation : hint_range(0.0, 1.0) = 1.0;
uniform int cell_seed = 0;
uniform float blend_sharpness = 4.0;

#ifdef TRIPLANAR
varying vec3 world_position;
varying vec3 world_normal;
#endif

void vertex() {
#ifdef TRIPLANAR
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = MODEL_NORMAL_MATRIX * NORMAL;
#endif
}

#ifdef WRITE_STREAMING_LOD
#include "res://addons/pbr_material_generator/shaders/streaming_lod.gdshaderinc"
#endif

vec3 unpack_normal(vec4 texel) {
	vec2 xy = texel.xy * 2.0 - 1.0;
	return vec3(xy, sqrt(max(0.0, 1.0 - dot(xy, xy))));
}

void sample_plane(vec2 q, vec2 dx, vec2 dy, out vec3 albedo, out vec3 normal, out vec3 orm) {
#ifdef HEX_TILING
	vec2 grid = q * cells;
	vec3 barycentric;
	ivec2 v1;
	ivec2 v2;
	ivec2 v3;
	hex_triangle_grid(grid, barycentric, v1, v2, v3);
#ifdef HEX_SINGLE_READ
	ivec2 v = barycentric.x >= max(barycentric.y, barycentric.z) ? v1 : (barycentric.y >= barycentric.z ? v2 : v3);
	vec2 c;
	mat2 m;
	hex_cell(v, grid, cells, rotation, cell_seed, c, m);
	albedo = textureGrad(albedo_texture, c, m * dx, m * dy).rgb;
	normal = unpack_normal(textureGrad(normal_texture, c, m * dx, m * dy));
	normal.xy = hex_rotate_normal_xy(normal.xy, m, false);
	orm = textureGrad(orm_texture, c, m * dx, m * dy).rgb;
#else
	vec2 c1;
	vec2 c2;
	vec2 c3;
	mat2 m1;
	mat2 m2;
	mat2 m3;
	hex_cell(v1, grid, cells, rotation, cell_seed, c1, m1);
	hex_cell(v2, grid, cells, rotation, cell_seed, c2, m2);
	hex_cell(v3, grid, cells, rotation, cell_seed, c3, m3);
	vec4 a1 = textureGrad(albedo_texture, c1, m1 * dx, m1 * dy);
	vec4 a2 = textureGrad(albedo_texture, c2, m2 * dx, m2 * dy);
	vec4 a3 = textureGrad(albedo_texture, c3, m3 * dx, m3 * dy);
#ifdef HISTOGRAM_PRESERVING
	vec3 w = hex_blend_weights(barycentric, vec3(a1.a, a2.a, a3.a));
	albedo = histogram_albedo(a1.rgb, a2.rgb, a3.rgb, w, histogram_lod(albedo_texture, dx, dy));
#else
	vec3 w = hex_blend_weights(barycentric, vec3(dot(a1.rgb, ANTI_TILING_LUMA), dot(a2.rgb, ANTI_TILING_LUMA), dot(a3.rgb, ANTI_TILING_LUMA)));
	albedo = w.x * a1.rgb + w.y * a2.rgb + w.z * a3.rgb;
#endif
	vec3 n1 = unpack_normal(textureGrad(normal_texture, c1, m1 * dx, m1 * dy));
	vec3 n2 = unpack_normal(textureGrad(normal_texture, c2, m2 * dx, m2 * dy));
	vec3 n3 = unpack_normal(textureGrad(normal_texture, c3, m3 * dx, m3 * dy));
	n1.xy = hex_rotate_normal_xy(n1.xy, m1, false);
	n2.xy = hex_rotate_normal_xy(n2.xy, m2, false);
	n3.xy = hex_rotate_normal_xy(n3.xy, m3, false);
	normal = normalize(w.x * n1 + w.y * n2 + w.z * n3);
#ifdef HEX_ALBEDO_NORMAL_ONLY
	orm = textureGrad(orm_texture, q, dx, dy).rgb;
#else
	vec3 o1 = textureGrad(orm_texture, c1, m1 * dx, m1 * dy).rgb;
	vec3 o2 = textureGrad(orm_texture, c2, m2 * dx, m2 * dy).rgb;
	vec3 o3 = textureGrad(orm_texture, c3, m3 * dx, m3 * dy).rgb;
#ifdef HISTOGRAM_PRESERVING
	orm = histogram_orm(o1, o2, o3, w, histogram_lod(orm_texture, dx, dy));
#else
	orm = w.x * o1 + w.y * o2 + w.z * o3;
#endif
#endif
#endif
#else
	albedo = textureGrad(albedo_texture, q, dx, dy).rgb;
	normal = unpack_normal(textureGrad(normal_texture, q, dx, dy));
	orm = textureGrad(orm_texture, q, dx, dy).rgb;
#endif
}

#ifdef TRIPLANAR
vec3 project(vec3 position, vec3 dpdx, vec3 dpdy, vec3 surface_normal, vec3 tangent, vec3 bitangent, vec3 axis, out vec3 albedo, out vec3 orm) {
	vec2 q = vec2(dot(position, tangent), -dot(position, bitangent));
	vec2 dx = vec2(dot(dpdx, tangent), -dot(dpdx, bitangent));
	vec2 dy = vec2(dot(dpdy, tangent), -dot(dpdy, bitangent));
	vec3 normal;
	sample_plane(q, dx, dy, albedo, normal, orm);
	vec3 whiteout = vec3(normal.xy + vec2(dot(surface_normal, tangent), dot(surface_normal, bitangent)),
			normal.z * abs(dot(surface_normal, axis)));
	return tangent * whiteout.x + bitangent * whiteout.y + axis * whiteout.z;
}
#endif

void fragment() {
	vec3 albedo;
	vec3 orm;
#ifdef TRIPLANAR
	vec3 n = normalize(world_normal);
	vec3 side = mix(vec3(-1.0), vec3(1.0), step(0.0, n));
	vec3 weights = pow(abs(n), vec3(blend_sharpness));
	weights /= weights.x + weights.y + weights.z;
	vec3 p = world_position * tiles_per_metre;
	vec3 dpdx = dFdx(p);
	vec3 dpdy = dFdy(p);
#ifdef WRITE_STREAMING_LOD
	STREAMING_LOD = min(min(projection_streaming_lod(dpdx.zy, dpdy.zy, weights.x),
			projection_streaming_lod(dpdx.xz, dpdy.xz, weights.y)),
			projection_streaming_lod(dpdx.xy, dpdy.xy, weights.z));
#endif
	vec3 albedo_x;
	vec3 albedo_y;
	vec3 albedo_z;
	vec3 orm_x;
	vec3 orm_y;
	vec3 orm_z;
	vec3 normal_x = project(p, dpdx, dpdy, n, vec3(0.0, 0.0, -side.x), vec3(0.0, 1.0, 0.0), vec3(side.x, 0.0, 0.0), albedo_x, orm_x);
	vec3 normal_y = project(p, dpdx, dpdy, n, vec3(side.y, 0.0, 0.0), vec3(0.0, 0.0, -1.0), vec3(0.0, side.y, 0.0), albedo_y, orm_y);
	vec3 normal_z = project(p, dpdx, dpdy, n, vec3(side.z, 0.0, 0.0), vec3(0.0, 1.0, 0.0), vec3(0.0, 0.0, side.z), albedo_z, orm_z);
	albedo = weights.x * albedo_x + weights.y * albedo_y + weights.z * albedo_z;
	orm = weights.x * orm_x + weights.y * orm_y + weights.z * orm_z;
	vec3 world = normalize(weights.x * normal_x + weights.y * normal_y + weights.z * normal_z);
	NORMAL = normalize((VIEW_MATRIX * vec4(world, 0.0)).xyz);
#else
	vec2 q = UV * tiles;
	vec2 dx = dFdx(q);
	vec2 dy = dFdy(q);
	vec3 normal;
	sample_plane(q, dx, dy, albedo, normal, orm);
#ifdef WRITE_STREAMING_LOD
	STREAMING_LOD = streaming_lod(dx, dy);
#endif
	NORMAL = normalize(TANGENT * normal.x + BINORMAL * normal.y + NORMAL * normal.z);
#endif
	ALBEDO = albedo;
	ROUGHNESS = orm.g;
	METALLIC = orm.b;
#ifdef WRITE_AO
	AO = orm.r;
#endif
}
