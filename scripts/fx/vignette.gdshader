shader_type canvas_item;
render_mode unshaded;
// Darkens the corners in dithered steps.

uniform vec4 tint : source_color = vec4(0.024, 0.027, 0.059, 1.0);
uniform float amount = 0.5;

const float BAYER[16] = float[16](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);

void fragment() {
	vec2 d = (SCREEN_UV - 0.5) * 2.0;
	float v = smoothstep(0.62, 1.5, length(d * vec2(0.98, 1.02)));
	ivec2 p = ivec2(FRAGCOORD.xy) & ivec2(3);
	COLOR = vec4(tint.rgb, floor(v * amount * 14.0 + BAYER[p.x + p.y * 4] / 16.0) / 14.0);
}
