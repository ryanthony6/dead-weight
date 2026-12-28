shader_type canvas_item;
render_mode unshaded;
// Rings of bent light running outward from big impacts. Only on screen while one is alive.

uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_nearest;
uniform vec4 rings[3];  // centre in pixels, radius, strength in pixels
uniform float width = 26.0;

void fragment() {
	vec2 px = SCREEN_UV / SCREEN_PIXEL_SIZE;
	vec2 move = vec2(0.0);
	float shine = 0.0;
	for (int i = 0; i < 3; i++) {
		if (rings[i].w <= 0.0) {
			continue;
		}
		vec2 d = px - rings[i].xy;
		float r = length(d);
		float t = (r - rings[i].z) / width;
		if (abs(t) < 1.0) {
			float wave = sin(t * 3.14159) * (1.0 - abs(t));
			move += d / max(r, 1.0) * wave * rings[i].w;
			shine += max(0.0, wave) * rings[i].w * 0.012;
		}
	}
	vec3 c = texture(screen, SCREEN_UV - floor(move + 0.5) * SCREEN_PIXEL_SIZE).rgb;
	COLOR = vec4(c + shine * vec3(0.6, 1.0, 0.9), 1.0);
}
