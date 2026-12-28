shader_type canvas_item;
render_mode unshaded;
// Darkness with a hole around the diver's lamp, in dithered steps.

uniform vec4 tint : source_color = vec4(0.02, 0.03, 0.07, 1.0);
uniform vec2 lamp;  // screen pixels
uniform float reach = 150.0;
uniform float amount = 0.0;

const float BAYER[16] = float[16](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);

void fragment() {
	vec2 px = SCREEN_UV / SCREEN_PIXEL_SIZE;
	float v = smoothstep(0.35, 1.25, length((px - lamp) * vec2(1.0, 0.9)) / reach) * amount;
	ivec2 p = ivec2(FRAGCOORD.xy) & ivec2(3);
	COLOR = vec4(tint.rgb, floor(v * 16.0 + BAYER[p.x + p.y * 4] / 16.0) / 16.0);
}
