// Pixel surfaces shared by the ground, characters and props.
global uniform bool pixel_textures;
global uniform float base_brightness;
global uniform vec3 daylight_share;
const float PIXELS_PER_METRE = 14.0;

// Four independent linear masks: dry brush, split grain, stonework, gravel.
uniform sampler2D brushwork : repeat_enable, filter_linear_mipmap;

// Match the sun's slightly warm linear colour. The remaining paint
// provides cool fill in shade and the full image without daylight.
vec3 paint_fill() {
	return base_brightness * (1.0 - daylight_share);
}

vec2 sample_position(vec2 p) {
	return (floor(p * PIXELS_PER_METRE) + 0.5) / PIXELS_PER_METRE;
}

vec4 pigment(vec2 coords) {
	// Sample a fixed mip per square regardless of camera movement.
	return textureLod(brushwork, coords, 1.65) - 0.5;
}

vec3 palette(vec3 base, float detail, vec2 p) {
	float lightness = dot(base, vec3(0.28, 0.6, 0.12));
	// Ordered dither between neighbouring tones, anchored to the model.
	vec2 cell = mod(floor(p * PIXELS_PER_METRE), 2.0);
	float dither = (2.0 * abs(cell.x - cell.y) + cell.y - 1.5) * 0.13;
	float value = sqrt(max(0.0, lightness * (0.93 + detail * 0.96)));
	float level = clamp(floor(11.0 * value + 0.42 + dither), 0.0, 10.0);
	// Ink, cold mineral tones and bone highlights.
	vec3 hue = clamp(base / max(lightness, 0.007), 0.0, 3.2);
	hue = floor(hue * 3.0 + 0.5) / 3.0;
	vec3 tint = mix(vec3(0.43, 0.86, 0.99), vec3(1.29, 1.02, 0.68), smoothstep(1.0, 6.0, level));
	vec3 ink = vec3(0.003, 0.006, 0.011);
	return ink + pow(level / 10.0, 2.35) * mix(tint, hue, 0.79) * tint;
}

vec3 finish_prop(vec4 paint, vec2 position, vec2 panel) {
	if (!pixel_textures) {
		return paint.rgb;
	}
	vec2 p = sample_position(position);
	vec4 marks = pigment(p / 2.86);
	float detail = marks.r * 1.31 + marks.a * 0.36;
	// Opaque kit alpha selects shingles, masonry or timber. Other assets
	// use the brush layer alone. Panel UVs span the individual cut faces.
	if (paint.a < 0.875) {
		vec2 uv = (floor(panel * 9.0) + 0.5) / 9.0;
		vec2 margin = min(uv, 1.0 - uv);
		float lip = 1.0 - smoothstep(0.03, 0.105, min(margin.x, margin.y));
		if (paint.a < 0.375) {
			detail = marks.r + marks.g * 0.96 + 0.27 * lip - 0.28 * uv.y;
		} else if (paint.a < 0.625) {
			detail = marks.b * 1.57 + marks.r * 0.78;
		} else {
			detail = marks.g * 1.99 + marks.r * 0.71 + 0.25 * lip - 0.09;
		}
	}
	return palette(paint.rgb, detail, p);
}

vec3 finish_floor(vec3 base, vec2 position, float flooring) {
	if (!pixel_textures) {
		return base;
	}
	vec2 p = sample_position(position);
	vec4 marks = pigment(p / 3.79);
	float detail = marks.a * 1.36 + pigment(p * 0.141).r * 0.8;
	if (flooring > 0.75) {
		// Unequal butt joints and a worn strip along the boards.
		float plank = (p.y + 0.5) * 4.0;
		float seam = fract(plank);
		float end = fract(p.x / 2.67 + floor(plank) * 0.39);
		detail = pigment(p.yx / 3.0).g * 1.54 + marks.r;
		// Mark the last row before each joint so every board has one dark edge.
		float side_joint = step(1.0, seam + 4.0 / PIXELS_PER_METRE);
		float end_joint = step(1.0, end + 1.0 / (2.67 * PIXELS_PER_METRE));
		detail -= 0.44 * max(side_joint, end_joint);
	} else if (flooring > 0.25) {
		detail = marks.b * 1.31 + 0.88 * marks.r;
	}
	return palette(base, detail, p);
}
