shader_type canvas_item;
render_mode blend_disabled;

#include "res://addons/pbr_material_generator/shaders/hex_tiling.gdshaderinc"

const int KIND_COLOR = 0;
const int KIND_LINEAR = 1;
const int KIND_GRAY = 2;
const int KIND_NORMAL = 3;
const int KIND_WEIGHTS = 4;

uniform sampler2D source_image : repeat_enable, filter_linear_mipmap;
uniform sampler2D weight_image : repeat_enable, filter_linear_mipmap;
uniform int kind = 0;
uniform vec2 output_size = vec2(1.0);
uniform vec2 chunk_origin = vec2(0.0);
uniform vec2 chunk_size = vec2(1.0);
uniform float repeats = 1.0;
uniform float aspect = 1.0;
uniform float cells = 1.0;
uniform float rotation = 1.0;
uniform int cell_seed = 0;
uniform bool directx_normals = false;

vec3 srgb_to_linear(vec3 c) {
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), c));
}

vec3 linear_to_srgb(vec3 c) {
	return mix(c * 12.92, 1.055 * pow(max(c, vec3(0.0)), vec3(1.0 / 2.4)) - 0.055, step(vec3(0.0031308), c));
}

vec4 decode(vec4 texel) {
	if (kind == KIND_COLOR) {
		return vec4(srgb_to_linear(texel.rgb), texel.a);
	}
	if (kind == KIND_NORMAL) {
		return vec4(texel.rgb * 2.0 - 1.0, texel.a);
	}
	return texel;
}

vec4 fetch(sampler2D image, vec2 coord, vec2 dx, vec2 dy) {
	vec2 to_uv = vec2(1.0, aspect);
	return textureGrad(image, coord * to_uv, dx * to_uv, dy * to_uv);
}

void fragment() {
	float rate = repeats / output_size.x;
	vec2 pixel = chunk_origin + floor(UV * chunk_size) + 0.5;
	vec2 q = pixel * rate;
	vec2 grid = q * cells;
	vec3 barycentric;
	ivec2 v1;
	ivec2 v2;
	ivec2 v3;
	hex_triangle_grid(grid, barycentric, v1, v2, v3);
	vec2 c1;
	vec2 c2;
	vec2 c3;
	mat2 m1;
	mat2 m2;
	mat2 m3;
	hex_cell(v1, grid, cells, rotation, cell_seed, c1, m1);
	hex_cell(v2, grid, cells, rotation, cell_seed, c2, m2);
	hex_cell(v3, grid, cells, rotation, cell_seed, c3, m3);
	vec2 step_x = vec2(rate, 0.0);
	vec2 step_y = vec2(0.0, rate);
	vec3 luma = vec3(
			fetch(weight_image, c1, m1 * step_x, m1 * step_y).r,
			fetch(weight_image, c2, m2 * step_x, m2 * step_y).r,
			fetch(weight_image, c3, m3 * step_x, m3 * step_y).r);
	vec3 w = hex_blend_weights(barycentric, luma);
	if (kind == KIND_WEIGHTS) {
		COLOR = vec4(w, 1.0);
	} else {
		vec4 s1 = decode(fetch(source_image, c1, m1 * step_x, m1 * step_y));
		vec4 s2 = decode(fetch(source_image, c2, m2 * step_x, m2 * step_y));
		vec4 s3 = decode(fetch(source_image, c3, m3 * step_x, m3 * step_y));
		if (kind == KIND_NORMAL) {
			s1.xy = hex_rotate_normal_xy(s1.xy, m1, directx_normals);
			s2.xy = hex_rotate_normal_xy(s2.xy, m2, directx_normals);
			s3.xy = hex_rotate_normal_xy(s3.xy, m3, directx_normals);
		}
		vec4 blended = w.x * s1 + w.y * s2 + w.z * s3;
		if (kind == KIND_COLOR) {
			COLOR = vec4(linear_to_srgb(blended.rgb), 1.0);
		} else if (kind == KIND_NORMAL) {
			vec3 n = normalize(blended.xyz);
			COLOR = vec4(n * 0.5 + 0.5, 1.0);
		} else if (kind == KIND_GRAY) {
			COLOR = vec4(vec3(blended.r), 1.0);
		} else {
			COLOR = vec4(blended.rgb, 1.0);
		}
	}
}
