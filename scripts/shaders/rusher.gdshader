shader_type canvas_item;
uniform float flash_amount = 0.;
uniform float charge = 0.;
uniform float pulse = 0.;
uniform bool dimmed = false;

void fragment() {
	vec4 c = COLOR;
	float neon = smoothstep(.87,1.,c.r)*smoothstep(.26,.53,c.g)*(1.-smoothstep(.12,.42,c.b));
	if (dimmed) {
		c.rgb *= 1.-neon*.72;
	} else {
		c.rgb += vec3(.95,.48,.07)*neon*(pulse*.46+charge);
		c.rgb += vec3(.42,.14,.012)*charge*smoothstep(.04,.3,c.r);
	}
	c.rgb = mix(c.rgb,vec3(1.,.09,.08),flash_amount);
	COLOR = c;
}
