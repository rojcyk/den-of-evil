// Distance across the ground, independent of orbit, zoom and screen size.
uniform vec4 horizon_color : source_color;
uniform float view_limit;

float horizon_fade(vec2 offset) {
	float radius = length(offset);
	// Clearing the last few fragments also avoids any residual silhouette
	// from low-precision conversion of the environment colour on Mobile.
	if (radius >= view_limit) {
		discard;
	}
	return smoothstep(view_limit - 7.0, view_limit, radius);
}
