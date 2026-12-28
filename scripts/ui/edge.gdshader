shader_type canvas_item;
// Red closing in from the edges of the screen, in dithered steps. Used for damage and low air.

uniform float amount : hint_range(0.0, 1.0) = 0.0;
uniform vec2 size = vec2(480.0, 270.0);

const int BAYER[16] = int[16](0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5);

void fragment() {
	vec2 px = floor(UV * size);
	vec2 inset = min(px, size - 1.0 - px);
	float depth = 1.0 - min(inset.x, inset.y) / (14.0 + 30.0 * amount);
	float level = clamp(depth, 0.0, 1.0) * amount;
	float dither = (float(BAYER[int(mod(px.y, 4.0)) * 4 + int(mod(px.x, 4.0))]) + 0.5) / 16.0;
	float on = step(dither, level * 1.4);
	COLOR = vec4(0.788, 0.184, 0.271, on * 0.7);
}
