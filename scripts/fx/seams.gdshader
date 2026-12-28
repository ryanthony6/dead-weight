shader_type canvas_item;
render_mode blend_add, unshaded;
// Light under the city's floor. It shows through the darkest lines of the baked floor and swells like a breath.

uniform sampler2D floor_picture : filter_nearest;
uniform sampler2D open_floor : filter_nearest;  // one texel per tile, white where there is floor
uniform vec2 picture_offset;  // where this quad starts inside the picture, in pixels
uniform vec2 size;
uniform float dark = 0.1;  // floor pixels below this brightness count as seams
uniform vec4 tint : source_color = vec4(0.36, 0.72, 0.42, 1.0);
uniform float breath = 0.0;  // 0..1, sent every frame so everything can breathe together
uniform float power = 0.32;

float is_dark(ivec2 at) {
	return step(dot(texelFetch(floor_picture, at, 0).rgb, vec3(0.35, 0.5, 0.15)), dark);
}

void fragment() {
	vec2 p = floor(UV * size);
	ivec2 at = ivec2(p + picture_offset);
	// a dark pixel only counts when it is part of a line, which leaves out stray specks
	float around = is_dark(at + ivec2(1, 0)) + is_dark(at - ivec2(1, 0)) + is_dark(at + ivec2(0, 1)) + is_dark(at - ivec2(0, 1))
			+ is_dark(at + ivec2(1, 1)) + is_dark(at - ivec2(1, 1)) + is_dark(at + ivec2(1, -1)) + is_dark(at + ivec2(-1, 1));
	float seam = is_dark(at) * step(1.5, around);
	// it starts in the middle of the room and reaches the walls last
	float far = length((p - size * 0.5) / size) * 1.5;
	float wave = smoothstep(far - 0.35, far + 0.25, breath * 1.5);
	float patchy = 0.55 + 0.45 * sin(p.x * 0.031 + 1.3) * sin(p.y * 0.043 + p.x * 0.011);
	float light = floor(wave * patchy * 5.0 + 0.5) / 5.0;
	COLOR = vec4(tint.rgb * seam * light * power * texture(open_floor, UV).r, 1.0);
}
