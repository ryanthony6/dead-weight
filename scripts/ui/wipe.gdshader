shader_type canvas_item;
// Everything outside the circle is dark, with a brass rim like a porthole.

uniform vec2 center = vec2(240.0, 135.0);
uniform float radius = 400.0;
uniform vec2 size = vec2(480.0, 270.0);

void fragment() {
	vec2 px = floor(UV * size) + 0.5;
	float d = distance(px, center);
	if (d < radius) {
		COLOR = vec4(0.0);
	} else if (d < radius + 2.0 && radius > 0.5) {
		COLOR = vec4(0.973, 0.769, 0.314, 1.0);
	} else if (d < radius + 5.0 && radius > 0.5) {
		COLOR = vec4(0.659, 0.263, 0.180, 1.0);
	} else {
		COLOR = vec4(0.024, 0.027, 0.059, 1.0);
	}
}
