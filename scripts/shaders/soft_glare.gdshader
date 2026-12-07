// Tones down glare on the floor: bright reflections (puddles, wet slabs) are squashed toward the
// mid tones and colors are slightly washed out, so characters stand out against the ground.
// Mid and dark tones stay about the same.
shader_type canvas_item;

uniform float highlight_squash = 1.6;   // higher = bright spots get dimmer
uniform float desaturate = 0.3;         // 0 = keep colors, 1 = grey

void fragment() {
	vec4 c = texture(TEXTURE, UV) * COLOR;
	float l = max(c.r, max(c.g, c.b));
	float nl = l * (1.0 + highlight_squash * 0.3) / (1.0 + highlight_squash * l);
	c.rgb *= nl / max(l, 0.0001);
	float grey = dot(c.rgb, vec3(0.3, 0.59, 0.11));
	c.rgb = mix(c.rgb, vec3(grey), desaturate);
	COLOR = c;
}
