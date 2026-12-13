shader_type canvas_item;

uniform float flash_amount = 0.0;
uniform float phase = 0.0;
uniform float flare = 0.0;

void fragment() {
	vec4 c = COLOR;
	c.rgb = mix(c.rgb,vec3(1.,.08,.15),flash_amount);
	if (phase > .001) {
		vec2 cell = floor(UV * vec2(192.,128.));
		float noise = fract(sin(dot(cell,vec2(37.17,71.93))) * 1357.17);
		float edge = smoothstep(.13,.96,phase);
		float heat = 1.-smoothstep(edge,edge+.24,noise);
		c.rgb = mix(c.rgb,vec3(1.,.11,.53),smoothstep(.0,.54,phase)*.84);
		c.rgb = mix(c.rgb,vec3(1.,.83,.98),heat*smoothstep(.03,.21,phase));
		if (noise < edge) discard;
	}
	c.rgb += vec3(.32,.07,.18) * flare;
	COLOR = c;
}
