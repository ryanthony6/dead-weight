shader_type canvas_item;
render_mode blend_add, unshaded;
// Slanted shafts of light with dust hanging in them.

uniform vec2 size;
uniform vec4 beams[6];  // x at the top, width, length, phase
uniform int count = 4;
uniform float slant = 0.55;  // sideways pixels per pixel down
uniform vec4 tint : source_color = vec4(0.47, 0.83, 0.7, 1.0);
uniform float power = 0.13;

const float BAYER[16] = float[16](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);

float hash(vec2 p) {
	p = fract(p * vec2(0.1031, 0.1130));
	p += dot(p, p.yx + 33.33);
	return fract((p.x + p.y) * p.x * 7.13);
}

void fragment() {
	vec2 p = floor(UV * size);
	float light = 0.0;
	for (int n = 0; n < count; n++) {
		vec4 b = beams[n];
		float down = p.y / b.z;
		if (down > 1.25) {
			continue;
		}
		float half_w = b.y * (0.5 + 0.55 * down);
		float off = (p.x - b.x - p.y * slant) / half_w;
		float sway = 0.8 + 0.2 * sin(TIME * 0.5 + b.w) * sin(TIME * 0.23 + b.w * 2.0);
		float edge = 1.0 - smoothstep(0.55, 1.0, abs(off));
		// brighter threads inside the shaft drift slowly sideways
		float thread = 0.72 + 0.28 * sin(off * 5.0 + b.w + TIME * 0.35) * sin(off * 9.0 - TIME * 0.22);
		light += edge * thread * sway * (1.0 - smoothstep(0.35, 1.0, down));
		// the pool where it lands
		vec2 pool = (p - vec2(b.x + b.z * 0.92 * slant, b.z * 0.92)) / vec2(b.y * 1.35, b.y * 0.62);
		light += 0.75 * sway * (1.0 - smoothstep(0.5, 1.0, length(pool)));
	}
	light = min(light, 1.2);
	int i = int(mod(p.x, 4.0)) + int(mod(p.y, 4.0)) * 4;
	float stepped = floor(light * 5.0 + BAYER[i] / 16.0) / 5.0;
	// dust: one speck per cell, only seen inside the light
	vec2 d = p + vec2(TIME * 3.0 + sin(TIME * 0.4 + p.y * 0.03) * 5.0, -TIME * 4.0);
	vec2 cell = floor(d / 13.0);
	vec2 at = floor(vec2(hash(cell), hash(cell + 7.7)) * 13.0);
	float speck = step(length(floor(d - cell * 13.0) - at), 0.5);
	speck *= 0.5 + 0.5 * sin(TIME * 1.6 + hash(cell + 3.1) * 40.0);
	COLOR = vec4(tint.rgb * (stepped * power + speck * light * 0.5), 1.0);
}
