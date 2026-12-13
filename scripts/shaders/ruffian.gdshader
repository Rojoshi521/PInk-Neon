shader_type canvas_item;
uniform float flash_amount = 0.0;
uniform float charge = 0.0;

float ink(vec3 c) {
	return smoothstep(.16,.48,c.r-c.g)*smoothstep(.04,.32,c.b-c.g);
}

void fragment() {
	vec4 c = COLOR;
	// Select the magenta ink on the face, chest and arm, excluding the flask.
	if (charge > 0.0 && (UV.y < .58 || UV.x < .2)) {
		vec2 dx = vec2(TEXTURE_PIXEL_SIZE.x*6.0,0.0);
		vec2 dy = vec2(0.0,TEXTURE_PIXEL_SIZE.y*6.0);
		float halo = ink(texture(TEXTURE,UV+dx).rgb)+ink(texture(TEXTURE,UV-dx).rgb)
			+ink(texture(TEXTURE,UV+dy).rgb)+ink(texture(TEXTURE,UV-dy).rgb);
		c.rgb += charge*(vec3(1.0,.03,.46)*halo*.23+vec3(.65,.53,.72)*ink(c.rgb));
	}
	c.rgb = mix(c.rgb,vec3(1.0,.08,.15),flash_amount);
	COLOR = c;
}
