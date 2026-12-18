shader_type canvas_item;
uniform vec4 flash_color : source_color = vec4(1.0, 0.08, 0.15, 1.0);
uniform float flash_amount = 0.0;
uniform bool ghostline = false;
uniform bool flow = false;
uniform int outfit = 0;
uniform vec4 signature : source_color = vec4(1.0);
void fragment() {
	// CanvasItem already applies the texture and modulate to COLOR.
	vec4 c = COLOR;
	if (outfit != 0) {
		vec3 base = c.rgb;
		float l = dot(base, vec3(.299,.587,.114));
		vec3 shadow = vec3(.04,.015,.105);
		vec3 mid = vec3(.30,.17,.60);
		vec3 high = signature.rgb;
		if (outfit == 5) {
			shadow = vec3(.035,.09,.23);
			mid = vec3(.06,.75,.94);
			high = vec3(.95,1.,1.);
		} else if (outfit == 8) {
			shadow = vec3(.16,.01,.23);
			mid = vec3(.98,.10,.44);
			high = vec3(1.,.83,.33);
		} else if (outfit == 10) {
			shadow = signature.rgb * .14;
			mid = signature.rgb * .87;
			high = vec3(1.,.83,.33);
		}
		vec3 dyed = mix(shadow,mid,smoothstep(.07,.50,l));
		dyed = mix(dyed,high,smoothstep(.48,.87,l));
		if (outfit == 10) {
			float band = abs(fract(UV.y + UV.x*.4 - TIME*.4)-.5);
			dyed += (1.-smoothstep(.01,.075,band))*vec3(.68,.51,.21);
		}
		// Preserve the original outlines, faces and highlights.
		float skin = smoothstep(.08,.28,base.r-base.b)*smoothstep(.02,.18,base.g-base.b);
		float mask = smoothstep(.035,.14,l)*(1.-smoothstep(.86,1.,l));
		c.rgb = mix(base,dyed,mask*(1.-.85*skin));
	}
	if (ghostline) {
		float l = dot(c.rgb, vec3(.299,.587,.114));
		vec3 silver = vec3(.75,.93,1.) * smoothstep(.12,.85,l);
		c.rgb = mix(silver, c.rgb * 1.5, smoothstep(.23,.6,max(c.r,max(c.g,c.b))-min(c.r,min(c.g,c.b))));
		c.rgb += vec3(.12,.42,.5)*step(.94,fract(UV.y*6.-TIME*.5));
	}
	if (flow && c.a > .05) {
		vec2 d = TEXTURE_PIXEL_SIZE * 2.0;
		float rim = min(min(texture(TEXTURE, UV+vec2(d.x,0.)).a, texture(TEXTURE, UV-vec2(d.x,0.)).a),
			min(texture(TEXTURE, UV+vec2(0.,d.y)).a, texture(TEXTURE, UV-vec2(0.,d.y)).a));
		float pulse = .5 + .5*sin(TIME*9. + UV.y*4.);
		c.rgb += mix(vec3(.12,.85,1.),vec3(1.,.05,.42),pulse)*(1.-rim)*(.65+.55*pulse);
	}
	c.rgb = mix(c.rgb, flash_color.rgb, flash_amount);
	COLOR = c;
}
