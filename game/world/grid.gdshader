shader_type spatial;
render_mode ambient_light_disabled, specular_disabled, diffuse_lambert;
#include "res://game/world/finish.gdshaderinc"
#include "res://game/world/horizon.gdshaderinc"

instance uniform int surface_layer = 0;
uniform vec2 player_position = vec2(0.0);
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
	slate = finish_floor(slate, world_xz, UV.x);
	if (show_grid) {
		vec2 edge = (0.5 - local) / pixel;
		float seam = 1.0 - smoothstep(0.0, 0.95, min(edge.x, edge.y));
		slate += vec3(0.030, 0.038, 0.045) * seam;
	}

	vec2 offset = world_xz - player_position;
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
	float fade = horizon_fade(offset);
	EMISSION = mix(slate, horizon_color.rgb, fade);
	ALBEDO = slate * (1.0 - fade);
}
