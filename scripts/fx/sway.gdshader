shader_type canvas_item;
// Rooted plants. Every pixel row slides sideways on its own, so the drawing stays crisp while it bends.

instance uniform float bend = 0.0;  // pixels at the tip
instance uniform float phase = 0.0;
uniform float frames = 4.0;
uniform float reach = 2.0;  // idle sway at the tip, pixels

varying vec4 shade;

void vertex() {
	shade = COLOR;
}

void fragment() {
	float h = 1.0 - UV.y;
	float idle = sin(TIME * 1.3 + phase - h * 1.6) + 0.45 * sin(TIME * 2.7 + phase * 1.7 - h * 2.4);
	float shift = floor((idle * reach + bend) * h * (0.35 + 0.65 * h) + 0.5);
	float x = UV.x - shift * TEXTURE_PIXEL_SIZE.x;
	vec4 c = texture(TEXTURE, vec2(x, UV.y));
	if (floor(x * frames) != floor(UV.x * frames)) {
		c.a = 0.0;
	}
	COLOR = c * shade;
}
