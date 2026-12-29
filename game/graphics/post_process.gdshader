shader_type spatial;
render_mode unshaded, fog_disabled, depth_draw_never, depth_test_disabled;

uniform sampler2D scene_color : hint_screen_texture, filter_nearest, repeat_disable;
uniform sampler2D scene_depth : hint_depth_texture, filter_nearest, repeat_disable;
uniform float occlusion_strength = 0.0;
uniform float film_strength = 0.0;
uniform int film_frame = 0;

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

// Mobile uses reversed Z, with the far plane at zero.
vec3 view_point(vec2 uv, mat4 inverse_projection) {
	float depth = textureLod(scene_depth, uv, 0.0).r;
	vec4 point = inverse_projection * vec4(uv * 2.0 - 1.0, depth, 1.0);
	return point.xyz / point.w;
}

// Prefer the neighbour on the same face when a silhouette crosses the pixel.
vec3 tangent_step(vec3 behind, vec3 ahead) {
	return dot(behind, behind) < dot(ahead, ahead) ? behind : ahead;
}

float ambient_occlusion(vec2 uv, vec2 pixel, mat4 inverse_projection, mat4 inverse_view) {
	vec3 point = view_point(uv, inverse_projection);
	if (point.z < -100.0 || any(lessThan(min(uv, 1.0 - uv), pixel))) {
		return 0.0;
	}
	vec2 x = vec2(pixel.x, 0.0);
	vec2 y = vec2(0.0, pixel.y);
	vec3 dx = tangent_step(point - view_point(uv - x, inverse_projection),
		view_point(uv + x, inverse_projection) - point);
	vec3 dy = tangent_step(point - view_point(uv - y, inverse_projection),
		view_point(uv + y, inverse_projection) - point);
	if (max(abs(dx.z), abs(dy.z)) > 0.12) {
		return 0.0;
	}
	vec3 normal = normalize(cross(dx, dy));
	if (dot(normal, point) > 0.0) {
		normal = -normal;
	}

	// Two fixed rings at about 10 and 24 cm. Round offsets to whole pixels
	// so reconstructed positions match the centres of sampled texels.
	float metres_per_pixel = abs(2.0 * inverse_projection[1].y * point.z * pixel.y);
	vec2 radii = max(round(vec2(0.10, 0.17) / metres_per_pixel), vec2(1.0));
	const vec2 directions[8] = {
		vec2(1, 0), vec2(-1, 0), vec2(0, 1), vec2(0, -1),
		vec2(1, 1), vec2(-1, -1), vec2(1, -1), vec2(-1, 1)
	};
	float coverage = 0.0;
	for (int i = 0; i < 8; i++) {
		vec2 sample_uv = uv + directions[i] * pixel * (i < 4 ? radii.x : radii.y);
		if (any(lessThan(min(sample_uv, 1.0 - sample_uv), vec2(0.0)))) {
			continue;
		}
		vec3 delta = view_point(sample_uv, inverse_projection) - point;
		float distance_m = length(delta);
		float elevation = (dot(delta, normal) - 0.008) / max(distance_m, 0.001);
		coverage += smoothstep(0.05, 0.65, elevation) * (1.0 - smoothstep(0.10, 0.35, distance_m));
	}
	// Leave room for contact shadows on horizontal floors.
	float up = (mat3(inverse_view) * normal).y;
	float weight = 1.0 - 0.35 * smoothstep(0.7, 0.95, up);
	return 0.45 * weight * min(coverage / 2.6, 1.0);
}

// One signed, monochrome sample per screen pixel. The clock stops on pause.
float grain(uvec2 pixel) {
	uint n = pixel.x + 8191u * pixel.y;
	n ^= n >> 16u;
	n *= 0x7feb352du;
	n ^= n >> 15u;
	// Mix time after the pixel coordinates so later frames cannot slide the same pattern.
	n ^= uint(film_frame) * 0x9e3779b9u;
	n *= 0x846ca68bu;
	n ^= n >> 16u;
	return float(n) / 2147483648.0 - 1.0;
}

void fragment() {
	vec3 color = textureLod(scene_color, SCREEN_UV, 0.0).rgb;
	float peak = max(max(color.r, color.g), color.b);
	float shade = 0.0;
	// Spare the route, destination and lamp cores. The outline draws later.
	if (occlusion_strength > 0.0 && peak < 0.60) {
		shade = ambient_occlusion(SCREEN_UV, 1.0 / VIEWPORT_SIZE, INV_PROJECTION_MATRIX, INV_VIEW_MATRIX);
		shade *= occlusion_strength * (1.0 - smoothstep(0.18, 0.60, peak));
	}
	ALBEDO = vec3(0.0);
	ALPHA = shade;
	if (film_strength > 0.0) {
		color *= 1.0 - shade;
		float lightness = dot(color, vec3(0.28, 0.60, 0.12));
		float amplitude = 0.08 * sqrt(lightness) * (1.0 - smoothstep(0.30, 0.80, peak));
		ALBEDO = max(vec3(0.0), color + amplitude * film_strength * grain(uvec2(FRAGCOORD.xy)));
		ALPHA = 1.0;
	}
}
