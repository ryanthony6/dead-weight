shader_type canvas_item;
render_mode blend_add;
// Rippling light on the sea floor. Two scrolled copies of one tiling web of lines, kept where both agree.

uniform sampler2D web : filter_linear, repeat_enable;
uniform sampler2D open_floor : filter_nearest;  // one texel per tile, white where light may fall
uniform vec2 size;  // of the quad, in pixels
uniform vec4 tint : source_color = vec4(0.47, 0.83, 0.7, 1.0);
uniform float power = 0.2;

const float BAYER[16] = float[16](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);

void fragment() {
	vec2 p = floor(UV * size);
	vec2 q = p * vec2(1.0, 1.35) / 150.0;
	q += 0.012 * vec2(sin(p.y * 0.045 + TIME * 0.7), cos(p.x * 0.04 + TIME * 0.6));
	float a = texture(web, q + TIME * vec2(0.018, 0.011)).r;
	float b = texture(web, q * 1.27 + vec2(0.4, 0.2) - TIME * vec2(0.013, 0.017)).r;
	float v = a * b;
	// large slow patches of brighter and dimmer water
	v += 0.07 * sin(p.x * 0.013 + TIME * 0.31) * sin(p.y * 0.017 - TIME * 0.23);
	int i = int(mod(p.x, 4.0)) + int(mod(p.y, 4.0)) * 4;
	float grain = (BAYER[i] / 16.0 - 0.5) * 0.07;
	float step_1 = step(0.76, v + grain);
	float step_2 = step(0.88, v + grain);
	float light = (step_1 * 0.5 + step_2 * 0.5) * texture(open_floor, UV).r;
	COLOR = vec4(tint.rgb * light * power, 1.0);
}
