shader_type canvas_item;

// The city clock stops on pause. Each drop uses the same phase on the
// streak above the rooftops and the splash below the characters.
uniform float elapsed;
varying flat float life;
varying flat float airborne;
varying vec2 pixel;

void vertex() {
	life = fract(elapsed * 0.92 + INSTANCE_CUSTOM.x);
	airborne = INSTANCE_CUSTOM.y;
	if (airborne > 0.5) {
		pixel = VERTEX * vec2(2.0, 13.5);
		VERTEX = pixel + vec2(1.5 - 0.12 * pixel.y, -12.5);
		VERTEX += vec2(88.0, -730.0) * (1.0 - life);
		if (life <= 0.43) VERTEX = vec2(0.0);
	} else {
		pixel = VERTEX * vec2(27.0, 14.0);
		VERTEX = pixel;
		if (life >= 0.23) VERTEX = vec2(0.0);
	}
}

void fragment() {
	if (airborne > 0.5) {
		float streak = 1.0 - smoothstep(0.2, 1.55, abs(pixel.x));
		COLOR *= vec4(0.57, 0.81, 1.0, 0.263 * streak);
	} else {
		float radius = length(pixel * vec2(1.0, 2.0));
		float ring = 1.0 - smoothstep(0.15, 1.8, abs(radius - 2.0 - life * 99.0));
		vec2 offset = vec2(abs(pixel.x) - life * 67.0, pixel.y + sin(life * 13.0) * 9.0 - 1.5);
		float splash = 1.0 - smoothstep(0.25, 1.5, length(vec2(offset.x, max(0.0, abs(offset.y) - 1.5))));
		float alpha = max(ring * 0.42 * (1.0 - life / 0.23), splash * 0.47);
		COLOR *= vec4(mix(vec3(0.66, 0.77, 1.0), vec3(0.71, 0.93, 1.0), splash), alpha);
	}
}
