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
uniform float grid_opacity : hint_range(0.0, 1.0) = 1.0;
uniform bool show_road = false;
uniform sampler2D contact_mask : hint_default_black, filter_linear, repeat_disable;
uniform vec4 contact_bounds;
uniform float contact_strength = 0.0;

uniform vec4 shadow_color : source_color;
varying vec3 world;
varying vec3 daylight;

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
	if (surface_layer == 0 && contact_strength > 0.0) {
		vec2 uv = (world_xz - contact_bounds.xy) * contact_bounds.zw;
		slate *= 1.0 - contact_strength * texture(contact_mask, uv).r;
	}
	// Dim the paint only. Grid and movement cues keep their original light.
	vec3 dimming = slate * (1.0 - base_brightness);
	daylight = vec3(0.0);
	if (daylight_share.r > 0.0) {
		// Tint only the missing daylight. Keep the floor grain in shade and
		// never let a bright swatch outshine the sunlit surface.
		float lightness = dot(slate, vec3(0.28, 0.6, 0.12));
		vec3 shade = min(slate, shadow_color.rgb * lightness);
		daylight = (slate - shade) * base_brightness;
	}
	if (show_grid) {
		vec2 edge = (0.5 - local) / pixel;
		float seam = 1.0 - smoothstep(0.0, 0.95, min(edge.x, edge.y));
		slate += vec3(0.030, 0.038, 0.045) * seam * grid_opacity;
	}

	vec2 offset = world_xz - player_position;
	if (surface_layer == hover_layer && tile == hover_tile) {
		slate += vec3(0.020, 0.029, 0.033);
	}
	// Keep the marker purely emissive so lanterns cannot push it into bloom.
	vec3 lit = slate;
	if (moving && surface_layer == destination_layer && tile == destination) {
		// Four inset corners leave the center of the selected tile clear.
		float half_pixel = 0.5 * max(pixel.x, pixel.y);
		float border = abs(max(local.x, local.y) - 0.405);
		float corners = smoothstep(0.22 - half_pixel, 0.22 + half_pixel, min(local.x, local.y));
		float stroke = 1.0 - smoothstep(half_pixel, 3.0 * half_pixel, border);
		float marker = stroke * corners;
		slate = mix(slate, vec3(0.95, 0.56, 0.23), marker);
		lit *= 1.0 - marker;
		dimming *= 1.0 - marker;
		daylight *= 1.0 - marker;
	}
	float fade = horizon_fade(offset);
	EMISSION = mix(slate - dimming - daylight, horizon_color.rgb, fade);
	// Godot multiplies the diffuse sum by ALBEDO, including the horizon
	// fade. Return only the paint we took out, without tinting the cues.
	daylight /= max(lit, vec3(0.00001));
	ALBEDO = lit * (1.0 - fade);
}

void light() {
	if (LIGHT_IS_DIRECTIONAL) {
		DIFFUSE_LIGHT += daylight * ATTENUATION;
	} else {
		// Retain the native Lambert response for lanterns and fires.
		DIFFUSE_LIGHT += max(dot(NORMAL, LIGHT), 0.0) * ATTENUATION * LIGHT_COLOR / PI;
	}
}
