shader_type canvas_item;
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
	float post = abs(mod(p.x+TIME*910.,785.)-392.);
	city *= .26+.74*smoothstep(8.,25.,post);
	vec2 near = vec2(mod(p.x+TIME*614.,914.)-457.,p.y);
	vec3 pink = vec3(1.,.12,.48);
	city += pink*(streak(near-vec2(94.,315.),158.)+streak(near-vec2(-192.,396.),192.));
	city += vec3(.16,.61,1.)*streak(near-vec2(-252.,356.),134.);
	city += pink*.18*exp(-abs(p.y-269.)*.047);
	COLOR = vec4(city,1.);
}
