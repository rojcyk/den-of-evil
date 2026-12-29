shader_type spatial;
render_mode unshaded, depth_draw_never, depth_test_inverted, fog_disabled;
stencil_mode read, compare_not_equal, 1;

// The invisible first pass masks all body parts together. Draw only the
// expanded rim outside that mask and behind the opaque scene.
uniform vec3 tint : source_color = vec3(1.0, 0.90, 0.65);
uniform float width_pixels = 2.0;
instance uniform bool on_raised_floor = false;

void vertex() {
	vec4 view = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	vec3 normal = MODELVIEW_NORMAL_MATRIX * NORMAL;
	vec2 direction = (PROJECTION_MATRIX * vec4(normal, 0.0)).xy * VIEWPORT_SIZE;
	// At long range limit how far the rim reaches beyond the feet.
	float pixels_per_unit = 0.5 * abs(PROJECTION_MATRIX[1].y) * VIEWPORT_SIZE.y / -view.z;
	float rim = min(width_pixels / pixels_per_unit, 0.07);
	// Bias along the camera ray so the floor under the rim won't outline
	// the soles. Raised ramps can also intersect the uphill side of a foot.
	// Allow extra clearance there, below the player-centered camera pivot.
	float contact = on_raised_floor ? smoothstep(0.30, 0.63, -view.y) : 0.0;
	view.xyz *= 1.0 - max(3.0 * rim, 0.50 * contact) / -view.z;
	POSITION = PROJECTION_MATRIX * view;
	vec2 offset = direction / max(length(direction), 0.001) * rim * pixels_per_unit;
	POSITION.xy += 2.0 * offset * POSITION.w / VIEWPORT_SIZE;
}

void fragment() {
	ALBEDO = tint;
	ALPHA = 1.0;
}
