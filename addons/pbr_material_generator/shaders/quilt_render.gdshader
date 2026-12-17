shader_type canvas_item;
render_mode blend_disabled;

uniform sampler2D source_image : filter_nearest, repeat_disable;
uniform sampler2D translations : filter_nearest, repeat_disable;
uniform ivec2 output_size;
uniform ivec2 analysis_size;

int scaled_shift(int shift, int input_side, int analysis_side) {
	int numerator = 2 * shift * input_side + analysis_side;
	int denominator = 2 * analysis_side;
	return numerator >= 0 ? numerator / denominator : -((-numerator + denominator - 1) / denominator);
}

void fragment() {
	ivec2 input_size = textureSize(source_image, 0);
	ivec2 layout_size = textureSize(translations, 0);
	ivec2 pixel = ivec2(UV * vec2(output_size));
	ivec2 cell = ((2 * pixel + 1) * layout_size) / (2 * output_size);
	vec2 shift = round(texelFetch(translations, clamp(cell, ivec2(0), layout_size - 1), 0).rg);
	ivec2 moved = ivec2(scaled_shift(int(shift.x), input_size.x, analysis_size.x),
			scaled_shift(int(shift.y), input_size.y, analysis_size.y));
	COLOR = texelFetch(source_image, clamp(pixel + moved, ivec2(0), input_size - 1), 0);
}
