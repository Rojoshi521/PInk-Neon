shader_type canvas_item;
uniform float flash_amount = 0.;
uniform vec4 lock_color : source_color = vec4(1.);
uniform float power = 0.;
uniform float heat = 0.;

void fragment() {
	vec4 c = COLOR;
	float bright = max(c.r,max(c.g,c.b));
	float sat = bright-min(c.r,min(c.g,c.b));
	float lights = smoothstep(.78,.99,bright)*smoothstep(.64,.85,sat);
	c.rgb = mix(c.rgb,lock_color.rgb*1.35,lights*power);
	c.rgb *= 1.-lights*heat*.82;
	c.rgb = mix(c.rgb,vec3(1.,.09,.08),flash_amount);
	COLOR = c;
}
