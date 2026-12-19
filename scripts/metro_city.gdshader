shader_type canvas_item;
uniform bool legend = false;
varying vec2 pos;
void vertex(){
	pos = VERTEX;
}

float streak(vec2 d, float span){
	return exp(-abs(d.y)*.16)*(1.-smoothstep(0.,span,abs(d.x)));
}

void fragment(){
	// Both panes share the same world coordinate across the carriage divider.
	vec2 p = pos;
	float x = fract((p.x+TIME*82.)/1160.);
	float y = (p.y-222.)/360.+.12;
	vec3 city = texture(TEXTURE, vec2(.92*x,y)).rgb;
	if (x<.085) {
		city = mix(texture(TEXTURE,vec2(.92*(1.+x),y)).rgb,city,smoothstep(0.,.085,x));
	}
	city *= vec3(1.55,1.32,1.5);
	if (legend) {
		float wave = sin(p.x*.009+TIME*1.4)*26. + sin(p.x*.023-TIME)*14.;
		float band = abs(p.y-318.-wave);
		vec3 lights = .54 + .46*cos(p.x*.007+vec3(0.,2.1,4.2)+TIME*1.35);
		city = mix(city, lights*dot(city,vec3(.58,1.1,.38)), .61);
		city += lights*(.58*exp(-.023*band)+.09);
		for (int i=0;i<4;i++) {
			float offset = p.y-307.-wave+float(i)*8.;
			city += lights*.38*exp(-.75*abs(offset));
		}
	}
	float post = abs(mod(p.x+TIME*910.,785.)-392.);
	city *= .26+.74*smoothstep(8.,25.,post);
	vec2 near = vec2(mod(p.x+TIME*614.,914.)-457.,p.y);
	vec3 pink = vec3(1.,.12,.48);
	city += pink*(streak(near-vec2(94.,315.),158.)+streak(near-vec2(-192.,396.),192.));
	city += vec3(.16,.61,1.)*streak(near-vec2(-252.,356.),134.);
	city += pink*.18*exp(-abs(p.y-269.)*.047);
	COLOR = vec4(city,1.);
}
