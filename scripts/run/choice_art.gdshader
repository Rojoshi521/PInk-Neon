shader_type canvas_item;
uniform bool black_shell = false;

// Let the panel show through the black gutters, retaining the inked shadows.
void fragment() {
	float value = max(max(COLOR.r, COLOR.g), COLOR.b);
	COLOR.a *= smoothstep(0.01, 0.085, value);
	if (black_shell) {
		// Preserve the cracked rim and contacts as silver reflections on black.
		float metal = dot(COLOR.rgb, vec3(0.38, 0.42, 0.20));
		// Use the original neon channel so the white light follows the cracks.
		float rim = max(0.0, COLOR.r - max(COLOR.g, COLOR.b));
		float silver = smoothstep(0.13, 0.98, metal) * metal;
		// Soft spill outside the chamfered case, in local 4x2 atlas coordinates.
		vec2 p = abs(fract(UV * vec2(4.0, 2.0)) - 0.5);
		float edge = max(max(p.x, p.y) - 0.366, (p.x + p.y - 0.636) * 0.707);
		float halo = 0.28 * exp(-abs(edge) * 25.0) * smoothstep(-0.025, 0.0, edge);
		float opacity = COLOR.a;
		COLOR.a += (1.0 - opacity) * halo;
		COLOR.rgb = vec3(mix(1.0, min(1.0, silver + 0.68 * rim + halo), opacity / max(COLOR.a, 0.0001)));
	}
}
