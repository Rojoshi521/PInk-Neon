shader_type canvas_item;

// Let the panel show through the black gutters, retaining the inked shadows.
void fragment() {
	float value = max(max(COLOR.r, COLOR.g), COLOR.b);
	COLOR.a *= smoothstep(0.01, 0.085, value);
}
