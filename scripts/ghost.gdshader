shader_type canvas_item;
render_mode unshaded;
// Afterimages: the sprite's outline filled with one colour.

varying vec4 vertex_color;

void vertex() {
	vertex_color = COLOR;
}

void fragment() {
	COLOR = vec4(vertex_color.rgb, texture(TEXTURE, UV).a * vertex_color.a);
}
