shader_type canvas_item;
render_mode unshaded;

uniform float radius = 7.0;
uniform float increment = 0.5;
uniform float aspect = 0.7291667;
uniform int erased_steps = 0;
uniform vec4 explosion_color : source_color;
uniform vec4 background_color : source_color;

void fragment() {
	// The quad is one source pixel per fragment; its center is the impact pixel.
	vec2 pixel = floor(UV * (radius * 2.0 + 1.0)) - vec2(radius);
	float distance_from_center = length(vec2(pixel.x, pixel.y / aspect));
	bool painted = false;
	bool erased = false;
	for (int i = 0; i < 16; i++) {
		float draw_radius = float(i) * increment;
		if (draw_radius <= radius && abs(distance_from_center - draw_radius) <= 0.5) {
			painted = true;
		}
		float erase_radius = radius - float(i) * increment;
		if (i < erased_steps && erase_radius >= 0.0 && abs(distance_from_center - erase_radius) <= 0.5) {
			erased = true;
		}
	}
	COLOR = erased ? background_color : (painted ? explosion_color : vec4(0.0));
}
