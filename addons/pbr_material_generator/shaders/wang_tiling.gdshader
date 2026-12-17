shader_type spatial;

#include "res://addons/pbr_material_generator/shaders/hex_tiling.gdshaderinc"

const int COLORS = 2;
const uint HORIZONTAL_EDGE = 0u;
const uint VERTICAL_EDGE = 1u;

uniform sampler2D albedo_texture : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_texture : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D orm_texture : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D cuts : filter_nearest, repeat_disable;
uniform bool has_normal = false;
uniform bool has_orm = false;
uniform float tiles = 1.0;
uniform int cut_size = 4;
uniform vec2 layer_offsets[4];

int edge_color(ivec2 edge, uint direction) {
	uint h = hex_hash((uint(edge.x) * 2654435761u) ^ hex_hash((uint(edge.y) * 2246822519u) ^ (direction * 3266489917u)));
	return int(h % uint(COLORS));
}

void fragment() {
	vec2 coord = UV * tiles;
	ivec2 cell = ivec2(floor(coord));
	int half_size = cut_size / 2;
	ivec2 pixel = min(ivec2(fract(coord) * float(cut_size)), ivec2(cut_size - 1));
	bool flip_x = pixel.x >= half_size;
	bool flip_y = pixel.y >= half_size;
	int x = flip_x ? cut_size - 1 - pixel.x : pixel.x;
	int y = flip_y ? cut_size - 1 - pixel.y : pixel.y;
	int across_color = edge_color(cell + ivec2(0, flip_y ? 1 : 0), HORIZONTAL_EDGE);
	int along_color = edge_color(cell + ivec2(flip_x ? 1 : 0, 0), VERTICAL_EDGE);
	int quadrant = (flip_x ? 1 : 0) + (flip_y ? 2 : 0);
	int row = (quadrant * COLORS + across_color) * COLORS + along_color;
	float threshold = texelFetch(cuts, ivec2(x + y, row), 0).r;
	vec2 offset = float(x - y) > threshold ? layer_offsets[across_color] : layer_offsets[COLORS + along_color];
	vec2 sample_coord = coord + offset;
	vec2 dx = dFdx(coord);
	vec2 dy = dFdy(coord);
	ALBEDO = textureGrad(albedo_texture, sample_coord, dx, dy).rgb;
	ROUGHNESS = 1.0;
	METALLIC = 0.0;
	if (has_orm) {
		ROUGHNESS = textureGrad(orm_texture, sample_coord, dx, dy).g;
	}
	if (has_normal) {
		NORMAL_MAP = textureGrad(normal_texture, sample_coord, dx, dy).rgb;
	}
}
