shader_type canvas_item;

uniform sampler2D destruction_mask : filter_nearest, repeat_disable;
uniform vec2 mask_size;
uniform vec2 source_origin;
uniform vec2 source_axis_x;
uniform vec2 source_axis_y;
varying vec2 source_position;

void vertex() {
	vec2 world_position = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
	source_position = source_origin + source_axis_x * world_position.x + source_axis_y * world_position.y;
}

void fragment() {
	vec2 pixel = floor(source_position);
	if (pixel.x >= 0.0 && pixel.y >= 0.0 && pixel.x < mask_size.x && pixel.y < mask_size.y) {
		COLOR.a *= texture(destruction_mask, (pixel + vec2(0.5)) / mask_size).a;
	}
}
