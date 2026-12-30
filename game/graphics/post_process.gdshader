shader_type spatial;
render_mode unshaded, fog_disabled, depth_draw_never, depth_test_disabled;

uniform sampler2D scene_color : hint_screen_texture, filter_nearest, repeat_disable;
uniform sampler2D scene_depth : hint_depth_texture, filter_nearest, repeat_disable;
uniform float outline_strength = 0.0;
uniform float outline_thickness = 0.0;
uniform float view_limit;
uniform float occlusion_strength = 0.0;
uniform float film_strength = 0.0;
uniform int film_frame = 0;

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

// Mobile uses reversed Z, with the far plane at zero.
float depth_at(vec2 uv) {
	return textureLod(scene_depth, uv, 0.0).r;
}

vec3 unproject(vec2 uv, float depth, mat4 inverse_projection) {
	vec4 point = inverse_projection * vec4(uv * 2.0 - 1.0, depth, 1.0);
	return point.xyz / point.w;
}

vec3 view_point(vec2 uv, mat4 inverse_projection) {
	return unproject(uv, depth_at(uv), inverse_projection);
}

// Draw on the far side of a depth break. Opposite samples cancel on
// sloping floors and grazing walls.
float contour_at(vec2 uv, float depth, vec2 offset, mat4 inverse_projection, mat4 inverse_view, vec2 center) {
	vec2 x = vec2(offset.x, 0.0);
	vec2 y = vec2(0.0, offset.y);
	vec2 horizontal = vec2(depth_at(uv - x), depth_at(uv + x));
	vec2 vertical = vec2(depth_at(uv - y), depth_at(uv + y));
	float edge = max(horizontal.x + horizontal.y, vertical.x + vertical.y) - 2.0 * depth;
	if (edge <= 0.0) {
		return 0.0;
	}
	vec2 closest = max(horizontal, vertical);
	float front = max(closest.x, closest.y);
	vec3 point = unproject(uv, front, inverse_projection);
	// Convert the depth step to metres at the foreground surface. Reject
	// tiny facets at a distance, and fade the ink before the stream boundary.
	float width = abs(2.0 * inverse_projection[1].y * point.z * offset.y);
	float threshold = max(0.055, 2.0 * width);
	float gap = edge * abs(inverse_projection[2].w) * point.z * point.z;
	vec2 world = (inverse_view * vec4(point, 1.0)).xz;
	float fade = smoothstep(view_limit * 0.6, view_limit, distance(world, center));
	return smoothstep(threshold, 2.0 * threshold, gap) * (1.0 - fade);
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
	// Spare the route, destination and lamp cores. The gold player rim draws later.
	if (peak < 0.60) {
		vec2 pixel = 1.0 / VIEWPORT_SIZE;
		if (occlusion_strength > 0.0) {
			shade = occlusion_strength * ambient_occlusion(SCREEN_UV, pixel, INV_PROJECTION_MATRIX, INV_VIEW_MATRIX);
		}
		if (outline_strength > 0.0 && outline_thickness > 0.0) {
			// Include the inner pixels so ink stays attached to thin ropes and twigs.
			float depth = depth_at(SCREEN_UV);
			float edge = 0.0;
			for (int radius = 1; radius <= int(outline_thickness); radius++) {
				edge = max(edge, contour_at(SCREEN_UV, depth, pixel * float(radius),
					INV_PROJECTION_MATRIX, INV_VIEW_MATRIX, NODE_POSITION_WORLD.xz));
			}
			shade = mix(shade, 0.92, edge * outline_strength);
		}
		shade *= 1.0 - smoothstep(0.18, 0.60, peak);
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
