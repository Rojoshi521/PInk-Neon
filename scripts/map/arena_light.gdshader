shader_type canvas_item;

// Floor masks draw in cell-local coordinates, including wall-mounted beams.
uniform vec2 centre;
uniform float half_width;
varying vec2 offset;

void vertex() {
	offset = VERTEX - centre;
}

void fragment() {
	float edge = abs(offset.x) + 2.0 * abs(offset.y);
	COLOR.a *= 1.0 - smoothstep(half_width - 5.0, half_width, edge);
}
