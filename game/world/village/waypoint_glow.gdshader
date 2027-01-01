shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled;

uniform float phase;
uniform float progress;
uniform float strength;
uniform float pulse = 1.0;
varying vec2 plane;

void vertex() {
	plane = VERTEX.xz;
}

void fragment() {
	// Light opens out from the centre and travels round the cut letters.
	float r = length(plane);
	float wave = dot(plane, vec2(cos(phase * 1.8), sin(phase * 1.8)));
	float glint = smoothstep(0.55, 1.1, wave) * smoothstep(0.8, 1.05, r);
	ALBEDO = pulse * mix(vec3(0.025, 0.37, 1.30), vec3(0.28, 1.19, 2.10), 0.34 + 0.16 * glint);
	ALPHA = strength * smoothstep(r - 0.3, r + 0.15, progress * 2.85);
}
