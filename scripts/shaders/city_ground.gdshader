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
	float seam = abs(tile.x) + abs(tile.y);
	float chroma = max(base.r, max(base.g,base.b)) - min(base.r,min(base.g,base.b));
	float shimmer = smoothstep(.12,.47,chroma);
	vec3 slab = base * tint.rgb;
	vec3 light = max(base - vec3(.45),vec3(0.0)) * shimmer;
	slab += light * vec3(.95,.86,1.25);
	slab *= (1.0 - .48 * smoothstep(.977,1.0,seam));
	COLOR = vec4(slab, 1.0);
}
