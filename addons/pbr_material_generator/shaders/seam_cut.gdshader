shader_type canvas_item;
render_mode blend_disabled;

uniform sampler2D source_image : filter_nearest, repeat_disable;
uniform sampler2D cuts : filter_nearest, repeat_disable;
uniform bool vertical = true;

void fragment() {
	ivec2 size = textureSize(source_image, 0);
	ivec2 pixel = ivec2(UV * vec2(size));
	int along = vertical ? pixel.y : pixel.x;
	int across = vertical ? pixel.x : pixel.y;
	int width = vertical ? size.x : size.y;
	vec2 cut = texelFetch(cuts, ivec2(along, 0), 0).rg;
	bool patched = float(across) >= cut.x && float(across) < cut.y;
	int shifted = (across + width / 2) % width;
	ivec2 from = pixel;
	if (!patched) {
		from = vertical ? ivec2(shifted, pixel.y) : ivec2(pixel.x, shifted);
	}
	COLOR = texelFetch(source_image, from, 0);
}
