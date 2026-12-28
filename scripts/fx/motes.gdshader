shader_type canvas_item;
render_mode unshaded;
// Marine snow: three layers of drifting specks that slide at different speeds with the camera.

uniform vec2 camera;
uniform float fall = 7.0;
uniform float amount = 0.5;
uniform vec4 tint : source_color = vec4(0.78, 0.95, 0.83, 1.0);

float hash(vec2 p) {
	p = fract(p * vec2(0.1031, 0.1130));
	p += dot(p, p.yx + 33.33);
	return fract((p.x + p.y) * p.x * 7.13);
}

float layer(vec2 px, float cell, float depth, float big) {
	vec2 p = px + camera * depth + vec2(TIME * 2.5 * depth + sin(TIME * 0.35 + depth * 9.0) * 6.0, -TIME * fall * depth);
	p = floor(p);
	vec2 c = floor(p / cell);
	float seed = hash(c + depth * 17.0);
	vec2 at = floor(vec2(hash(c + 5.3), hash(c + 11.9)) * (cell - big));
	vec2 d = p - c * cell - at;
	float inside = step(0.0, min(d.x, d.y)) * step(max(d.x, d.y), big - 1.0);
	return inside * step(0.35, seed) * (0.45 + 0.55 * sin(TIME * (0.5 + seed) + seed * 30.0));
}

void fragment() {
	vec2 px = floor(FRAGCOORD.xy);
	float v = layer(px, 34.0, 0.7, 1.0) * 0.5 + layer(px, 47.0, 1.0, 1.0) * 0.8 + layer(px, 83.0, 1.5, 2.0) * 0.55;
	COLOR = vec4(tint.rgb, clamp(v, 0.0, 1.0) * amount);
}
