shader_type canvas_item;
render_mode blend_disabled;

uniform sampler2D source_image : filter_linear_mipmap, repeat_disable;
uniform mat3 homography;

void fragment() {
	vec3 point = homography * vec3(UV, 1.0);
	COLOR = texture(source_image, point.xy / point.z);
}
