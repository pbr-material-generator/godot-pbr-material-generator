shader_type canvas_item;
render_mode blend_disabled;

uniform sampler2D source_image : filter_nearest, repeat_disable;
uniform sampler2D origins : filter_nearest, repeat_disable;
uniform ivec2 output_size;
uniform int candidate_rows;
uniform int random_seed;
uniform float tolerance = 0.1;
uniform float error_floor = 1e-4;

uint mix_bits(uint value) {
	uint state = value * 747796405u + 2891336453u;
	uint word = ((state >> ((state >> 28u) + 4u)) ^ state) * 277803737u;
	return (word >> 22u) ^ word;
}

float random_unit(ivec2 candidate, ivec2 origin) {
	uint bits = mix_bits(uint(random_seed));
	bits = mix_bits(bits ^ uint(origin.x));
	bits = mix_bits(bits ^ uint(origin.y));
	bits = mix_bits(bits ^ uint(candidate.x));
	bits = mix_bits(bits ^ uint(candidate.y));
	return float(bits >> 8u) / 16777216.0;
}

void fragment() {
	ivec2 pixel = ivec2(UV * vec2(output_size));
	ivec2 origin = ivec2(round(texelFetch(origins, ivec2(pixel.y, 0), 0).rg));
	float best = 3.4e38;
	int best_row = 0;
	for (int row = 0; row < candidate_rows; row++) {
		float error = texelFetch(source_image, ivec2(pixel.x, pixel.y * candidate_rows + row), 0).r;
		float score = (error + error_floor) * (1.0 + tolerance * random_unit(ivec2(pixel.x, row), origin));
		if (score < best) {
			best = score;
			best_row = row;
		}
	}
	COLOR = vec4(best, float(best_row), 0.0, 1.0);
}
