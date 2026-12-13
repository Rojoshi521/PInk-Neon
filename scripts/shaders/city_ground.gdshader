shader_type canvas_item;

// Local diamond coordinates keep joints narrow and independent of the source
// photo's perspective. Only the walkable top face is projected onto the ground.
varying vec2 tile;
varying vec4 tint;
void vertex() {
	tile = VERTEX / vec2(128.0,64.0);
	tint = COLOR;
}

void fragment() {
	vec3 base = texture(TEXTURE,UV).rgb;
	// Brushed midnight panels. Preserve the source markings and reflections.
	vec2 uv = vec2(tile.y + tile.x, tile.y - tile.x) * .5 + .5;
	vec2 edge = min(uv, 1.0 - uv);
	float seam = min(edge.x, edge.y);
	float aa = max(.003, fwidth(seam) * .55);
	float luma = dot(base, vec3(.22,.65,.13));
	float chroma = max(base.r, max(base.g,base.b)) - min(base.r,min(base.g,base.b));
	vec3 steel = mix(vec3(.042,.064,.125), vec3(.255,.322,.438), luma);
	vec3 slab = mix(steel,base * tint.rgb,.45);
	slab += max(base - vec3(.36), vec3(0.0)) * smoothstep(.12,.46,chroma) * vec3(1.2,.87,1.24);
	float bevel = 1.0 - smoothstep(.004,.004 + aa,abs(seam-.023));
	slab += vec3(.065,.092,.133) * bevel * (.65 - .3*tile.y);
	float pin = length((edge - vec2(.054)) * vec2(1.,1.));
	slab *= 1. - .62*(1.-smoothstep(.006,.012+aa,pin));
	slab *= .38 + .62*smoothstep(.005,.009+aa,seam);
	COLOR = vec4(slab,1.0);
}
