shader_type canvas_item;

// The original sheets have white gutters and dark outlines. Sample before
// blending so downscaled signs retain their ink outline against dark streets.
uniform bool enamel = true;
uniform bool paper = true;
uniform bool fixture = false;
uniform bool strip_light = false;
uniform vec4 tube : source_color = vec4(1.0,0.12,0.55,1.0);
uniform float power = 1.0;
// A few diagonal objects on the strip sheet share their bounding boxes
// with the next item. Clip in sheet coordinates so y-slices stay seamless.
uniform int cutout = 0;
uniform vec4 sign_region = vec4(0.0);
uniform bool mirrored_sign = false;
uniform vec4 sign_band = vec4(0.0);
uniform float sign_slope = 0.0;
uniform vec4 side_band = vec4(0.0);
uniform float side_slope = 0.0;
varying vec4 tint;

// Reverse only the lettering along its baseline on a mirrored facade.
vec2 readable_sign(vec2 p, vec4 band, float slope, inout bool ink) {
	float offset = p.x - (band.x + band.y) * 0.5;
	if (p.x > band.x && p.x < band.y && abs(p.y - band.z - offset * slope) < band.w) {
		ink = true;
		if (mirrored_sign) {
			return p - 2.0 * offset * vec2(1.0, slope);
		}
	}
	return p;
}

void vertex() {
	tint = COLOR;
}

vec4 sprite_sample(vec3 c, vec3 around) {
	float low = min(c.r, min(c.g, c.b));
	float high = max(c.r, max(c.g, c.b));
	float a = 1.0 - smoothstep(0.62, 0.91, low);
	// Keep white cores of neon lights where the surrounding pixels carry color.
	if (low > 0.62) {
		float chroma = max(around.r,max(around.g,around.b)) - min(around.r,min(around.g,around.b));
		a = max(a, smoothstep(.19,.37,chroma));
	}
	float lit = smoothstep(0.57, 0.99, high) * smoothstep(0.08, 0.32, high-low);
	vec3 paint = c * mix(vec3(0.58,0.66,0.88), vec3(1.22,1.15,1.12), lit);
	if (fixture) {
		float glass = smoothstep(.13,.36,c.r-c.g) * smoothstep(.10,.29,c.b-c.g);
		glass = max(glass, smoothstep(.80,1.0,high) * smoothstep(.5,.8,low));
		paint = mix(paint, mix(vec3(.14,.13,.22),tube.rgb * 1.25 + vec3(low*.32),power),glass);
	}
	return vec4(paint * a,a);
}

// Keep luminous signs and paint in color. Put neutral materials on the
// same blue-steel value scale as the modular street furniture.
vec3 finish(vec3 rgb) {
	float peak = max(rgb.r,max(rgb.g,rgb.b));
	float sat = peak - min(rgb.r,min(rgb.g,rgb.b));
	float luma = dot(rgb,vec3(.23,.65,.12));
	vec3 steel = mix(vec3(.023,.037,.088),vec3(.55,.67,.86),luma);
	vec3 coat = mix(steel,rgb,.36 + .64*smoothstep(.06,.47,sat));
	return mix(coat,rgb,smoothstep(.60,.95,peak));
}

void fragment() {
	if (mirrored_sign && !paper) {
		bool ink = false;
		vec2 p = readable_sign(UV / TEXTURE_PIXEL_SIZE, sign_band, .5, ink);
		COLOR = tint * texture(TEXTURE,p * TEXTURE_PIXEL_SIZE);
	} else if (paper) {
		vec2 dx = dFdx(UV)*0.25;
		vec2 dy = dFdy(UV)*0.25;
		vec2 px = UV / TEXTURE_PIXEL_SIZE;
		if ((cutout == 1 && px.x > 124.0 && px.y > 72.0) ||
			(cutout == 2 && px.x + 1.25*px.y > 305.) ||
			(cutout == 3 && (px.x + 1.43*px.y < 1550. || px.x + 1.43*px.y > 1717.))) {
			discard;
		}
		vec4 c = vec4(0.0);
		vec2 source = UV;
		bool ink = false;
		if (sign_region.z > 0.0) {
			vec2 p = (px - sign_region.xy) * 400.0 / sign_region.zw;
			p = readable_sign(p, sign_band, sign_slope, ink);
			p = readable_sign(p, side_band, side_slope, ink);
			source = (sign_region.xy + p * sign_region.zw / 400.0) * TEXTURE_PIXEL_SIZE;
		}
		for (int i=0; i<4; i++) {
			vec2 uv = source + (i<2 ? -dx : dx) + (i%2==0 ? -dy : dy);
			vec3 sample_rgb = textureLod(TEXTURE,uv,0.0).rgb;
			// White inside a sign is illuminated lettering, not sheet background.
			if (ink && min(sample_rgb.r, min(sample_rgb.g, sample_rgb.b)) > .62) {
				c += vec4(sample_rgb, 1.0) * .25;
				continue;
			}
			vec3 nearby = vec3(0.0);
			if (min(sample_rgb.r,min(sample_rgb.g,sample_rgb.b)) > .62) {
				vec2 pad = 3.0 * TEXTURE_PIXEL_SIZE;
				nearby = (textureLod(TEXTURE,uv+vec2(pad.x,0.),0.).rgb +
					textureLod(TEXTURE,uv-vec2(pad.x,0.),0.).rgb +
					textureLod(TEXTURE,uv+vec2(0.,pad.y),0.).rgb +
					textureLod(TEXTURE,uv-vec2(0.,pad.y),0.).rgb) * .25;
			}
			c += sprite_sample(sample_rgb,nearby) * .25;
		}
		vec3 rgb = c.rgb / max(c.a,0.001);
		COLOR = tint * vec4(enamel && !fixture && !ink ? finish(rgb) : rgb, c.a);
	} else if (strip_light) {
		// Only the pink phosphor and white core carry the current lamp hue.
		vec3 c = texture(TEXTURE, UV).rgb;
		float glass = smoothstep(.06,.45,c.r - c.g) + smoothstep(.65,.95,c.g);
		vec3 light = tube.rgb * 1.2 + vec3(.52 * c.g * c.g);
		COLOR.rgb = tint.rgb * mix(c, mix(vec3(.14,.13,.22),light,power), min(glass,1.));
	} else if (fixture) {
		vec3 c = texture(TEXTURE, UV).rgb;
		vec2 px = UV / TEXTURE_PIXEL_SIZE;
		bool lamp = (px.x < 149.0 && px.y < 648.0) || (px.x > 392.0 && px.y < 783.0);
		float hot = lamp ? smoothstep(.46,.91,c.r) : 0.0;
		vec3 glow = tube.rgb * (.62 + c.g*.78) + vec3(c.g*c.g*.58);
		COLOR.rgb = tint.rgb * mix(c, mix(vec3(.15,.08,.18), glow, power), hot);
	} else if (enamel) {
		COLOR.rgb = tint.rgb * finish(texture(TEXTURE,UV).rgb);
	}
}
