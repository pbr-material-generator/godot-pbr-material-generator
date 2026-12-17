shader_type canvas_item;
render_mode blend_disabled;

uniform sampler2D source_image : filter_nearest, repeat_disable;
uniform sampler2D joint_mask : filter_nearest, repeat_disable;
uniform float depth = 0.0;

void fragment() {
	ivec2 pixel = ivec2(UV * vec2(textureSize(source_image, 0)));
	float height = texelFetch(source_image, pixel, 0).r;
	float mask = texelFetch(joint_mask, pixel, 0).r;
	float sunk = depth + (1.0 - depth) * height - depth * mask;
	COLOR = vec4(vec3(clamp(sunk, 0.0, 1.0)), 1.0);
}
