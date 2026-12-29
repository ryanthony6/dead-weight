shader_type canvas_item;
// Black everywhere except around one light, which fades out in dithered steps.

uniform vec2 center = vec2(0.0);
uniform float radius = 50.0;
uniform vec2 size = vec2(480.0, 270.0);

const int BAYER[16] = int[16](0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5);

void fragment() {
	vec2 px = floor(UV * size);
	float far = (distance(px + 0.5, center) - radius * 0.55) / (radius * 0.45);
	float dither = (float(BAYER[int(mod(px.y, 4.0)) * 4 + int(mod(px.x, 4.0))]) + 0.5) / 16.0;
	COLOR = vec4(0.024, 0.027, 0.059, step(dither, far));
}
