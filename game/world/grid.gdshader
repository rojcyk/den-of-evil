shader_type spatial;
render_mode diffuse_lambert, specular_disabled;
#include "res://game/world/horizon.gdshaderinc"

instance uniform int surface_layer = 0;
uniform vec2 player_position = vec2(0.0);
uniform int player_layer = 0;
uniform bool moving = false;
uniform int destination_layer = 0;
uniform vec2 destination = vec2(0.0);
uniform int hover_layer = 0;
uniform vec2 hover_tile = vec2(1000000.0);
uniform bool show_grid = true;
uniform bool show_road = false;

varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 world_xz = world.xz;
	// Integer coordinates are tile centers. Measure seams in screen pixels.
	vec2 tile = floor(world_xz + 0.5);
	vec2 local = abs(world_xz - tile);
	vec2 pixel = fwidth(world_xz);
	vec3 slate = COLOR.rgb;
	if (show_road) {
		slate = mix(slate, slate * 0.50 + vec3(0.256, 0.191, 0.129), 1.0 - COLOR.a);
	}
	if (show_grid) {
		vec2 edge = (0.5 - local) / pixel;
		float seam = 1.0 - smoothstep(0.0, 0.95, min(edge.x, edge.y));
		slate += vec3(0.030, 0.038, 0.045) * seam;
	}

	// Keep the light near the player while the paving slides underneath.
	vec2 offset = world_xz - player_position;
	float pool = 1.0 - smoothstep(0.0, 10.0, length(offset + vec2(1.0, 0.0)));
	slate *= mix(0.70, 1.0, pool);
	if (moving) {
		slate += vec3(0.0, 0.017, 0.020) * (1.0 - smoothstep(0.3, 2.3, length(offset)));
	}
	if (surface_layer == hover_layer && tile == hover_tile) {
		slate += vec3(0.020, 0.029, 0.033);
	}
	if (moving && surface_layer == destination_layer && tile == destination) {
		// Four inset corners leave the center of the selected tile clear.
		float half_pixel = 0.5 * max(pixel.x, pixel.y);
		float border = abs(max(local.x, local.y) - 0.405);
		float corners = smoothstep(0.22 - half_pixel, 0.22 + half_pixel, min(local.x, local.y));
		float stroke = 1.0 - smoothstep(half_pixel, 3.0 * half_pixel, border);
		slate = mix(slate, vec3(0.95, 0.56, 0.23), stroke * corners);
	}
	float shadow = surface_layer == player_layer ? 1.0 - smoothstep(0.1, 0.51, length(offset)) : 0.0;
	ALBEDO = slate * (1.0 - 0.56 * shadow);
	FOG = vec4(horizon_color.rgb, horizon_fade(offset));
}
