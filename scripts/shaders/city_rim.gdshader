shader_type canvas_item;
render_mode unshaded;

// UV is distance along and across the rail, in world pixels. Round caps
// keep the neon continuous where two rails meet. Solid faces use zero UV.
void fragment() {
	if (UV.x > 1.0) {
		float along = UV.x - 100.0;
		float across = UV.y;
		float d = length(vec2(max(abs(along - 430.0) - 430.0,0.0),across));
		float core = 1.0 - smoothstep(1.1,1.6 + fwidth(across)*0.6,d);
		float bloom = 0.62*exp(-d*.19) + 0.28*exp(-d*.046);
		COLOR.rgb = mix(COLOR.rgb,vec3(1.0),core*.45);
		COLOR.a = max(core,bloom) * (1.0 - smoothstep(58.0,84.0,d));
	}
}
