shader_type canvas_item;
// Hit flash, status tint and a one-pixel coloured rim for elites.

uniform vec4 flash_color : source_color = vec4(1.0);
uniform float flash : hint_range(0.0, 1.0) = 0.0;
uniform vec4 tint : source_color = vec4(1.0, 1.0, 1.0, 0.0);
uniform vec4 rim : source_color = vec4(0.0);

varying vec4 vertex_color;

void vertex() {
	vertex_color = COLOR;
}

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	if (rim.a > 0.0 && c.a < 0.1) {
		vec2 p = TEXTURE_PIXEL_SIZE;
		float n = texture(TEXTURE, UV + vec2(p.x, 0.0)).a + texture(TEXTURE, UV - vec2(p.x, 0.0)).a
				+ texture(TEXTURE, UV + vec2(0.0, p.y)).a + texture(TEXTURE, UV - vec2(0.0, p.y)).a;
		if (n > 0.5) {
			c = rim;
		}
	}
	c.rgb = mix(c.rgb, tint.rgb, tint.a);
	c.rgb = mix(c.rgb, flash_color.rgb, flash);
	COLOR = c * vertex_color;
}
