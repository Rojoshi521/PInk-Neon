shader_type canvas_item;
render_mode unshaded;

uniform vec4 tube : source_color = vec4(1.0, .14, .6, 1.);
uniform float power = 1.0;

void fragment() {
	// Magenta and pale pink encode the neon tube and its hot core.
	vec3 art = COLOR.rgb;
	float mask = smoothstep(.04, .25, min(art.r, art.b) - art.g);
	vec3 hot = mix(tube.rgb, vec3(1.), smoothstep(.08, .72, art.g) * .83);
	COLOR.rgb = mix(art, mix(vec3(.075, .073, .13), hot, power), mask);
}
