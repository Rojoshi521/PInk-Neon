shader_type canvas_item;
uniform float flash_amount = 0.;
uniform float guard = 0.;
uniform float phase = 0.;
uniform float sweep = 0.;
uniform bool replica = false;

void fragment() {
	vec4 c = COLOR;
	float metal = smoothstep(.56,.9,c.r) * smoothstep(.19,.46,c.g);
	float shine = 1. - smoothstep(.0,.054,abs(fract(UV.x+UV.y*.42-sweep)-.5));
	if (!replica) {
		c.rgb += metal * shine * vec3(.42,.65,.73);
	}
	c.rgb = mix(c.rgb,vec3(.88,1.,1.),guard*(.18+.82*metal));
	c.rgb = mix(c.rgb,vec3(1.,.12,.3),flash_amount);
	if (phase > .01) {
		vec2 tile = floor(UV*vec2(102.,68.));
		float n = fract(sin(dot(tile,vec2(31.3,83.1)))*15967.2);
		if (n < phase) discard;
		c.rgb = mix(c.rgb,vec3(.76,1.,1.),1.-smoothstep(phase,phase+.17,n));
	}
	COLOR = c;
}
