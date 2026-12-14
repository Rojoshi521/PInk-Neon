shader_type canvas_item;
render_mode unshaded;

// Each copy advances on its own game clock so pausing freezes the distortion.
uniform float corruption = 0.0;
uniform float phase = 0.0;
uniform float flash_amount = 0.0;
varying vec4 tint;

void vertex() {
	tint = COLOR;
}

float noise1(float n) {
	return fract(sin(n * 17.17 + 5.21) * 4375.13);
}

void fragment() {
	// Use the undistorted derivatives even across cut lines to keep the sprite crisp.
	vec2 dx = dFdx(UV);
	vec2 dy = dFdy(UV);
	float row = UV.y / TEXTURE_PIXEL_SIZE.y;
	float tick = floor(phase * 12.0);
	float strip = floor(row / 19.0);
	float packet = noise1(strip + tick * 31.0);
	float burst = step(0.8, noise1(floor(phase * 2.5)));
	float tear = step(0.92 - burst * 0.12, packet);
	float shift = (noise1(strip * 7.0 + tick) - 0.5) * (10.0 + burst * 9.0);
	vec2 uv = UV + dx * tear * floor(shift);
	vec4 src = textureGrad(TEXTURE, uv, dx, dy);

	// Opposite colour fringes keep the silhouette readable between glitches.
	vec2 split = dx * (2.0 + tear * 2.0);
	float left = textureGrad(TEXTURE, uv + split, dx, dy).a;
	float right = textureGrad(TEXTURE, uv - split, dx, dy).a;
	float rim = max(textureGrad(TEXTURE, uv + dy * 1.5, dx, dy).a,
	                textureGrad(TEXTURE, uv - dy * 1.5, dx, dy).a);
	vec3 cyan = vec3(0.08, 1.0, 1.0);
	vec3 pink = vec3(1.0, 0.08, 0.62);
	vec3 fringe = mix(cyan, pink, step(left, right) * step(0.1, right));
	float edge = max(rim, max(left, right));

	float light = dot(src.rgb, vec3(0.30, 0.55, 0.15));
	vec3 ink = mix(vec3(0.055, 0.02, 0.19), vec3(0.34, 0.24, 0.95), smoothstep(0.0, 0.48, light));
	ink = mix(ink, cyan, smoothstep(0.38, 0.8, light));
	ink = mix(ink, src.rgb, 0.24);
	float scan = step(0.73, fract(row / 16.0));
	float sweep = 1.0 - smoothstep(0.0, 0.045, abs(fract(row / 540.0 + phase * 0.55) - 0.5));
	ink += cyan * (scan * 0.28 + sweep * 0.43) + pink * tear * 0.32;
	if (corruption > 0.0) {
		fringe = mix(vec3(1.0,0.015,0.1),vec3(1.0,0.92,0.93),step(left,right));
		ink = mix(vec3(0.025,0.012,0.048),vec3(0.92,0.035,0.14),smoothstep(0.24,0.82,light));
		ink += src.rgb*0.22 + vec3(1.0,0.08,0.12)*(scan*0.18 + tear*0.4 + sweep*0.6);
	}
	vec3 rgb = mix(fringe, ink, src.a) * tint.rgb;
	rgb = mix(rgb, vec3(1.0, 0.08, 0.15), flash_amount);
	COLOR = vec4(rgb, max(src.a, edge * 0.94) * tint.a);
}
