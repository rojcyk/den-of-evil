shader_type spatial;
render_mode diffuse_lambert, specular_disabled;

uniform vec2 player_position = vec2(0.0);
uniform bool moving = false;
uniform vec2 destination = vec2(0.0);
uniform vec2 hover_tile = vec2(1000000.0);
uniform bool show_debug = true;
uniform sampler2D blocked_cells : filter_nearest, repeat_disable, hint_default_black;

varying vec2 world_xz;

void vertex() {
	world_xz = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	// Integer coordinates are tile centers. Measure seams in screen pixels.
	vec2 tile = floor(world_xz + 0.5);
	vec2 local = abs(world_xz - tile);
	vec2 pixel = fwidth(world_xz);
	vec3 slate = vec3(0.048, 0.068, 0.092);
	if (show_debug) {
		vec2 edge = (0.5 - local) / pixel;
		float seam = 1.0 - smoothstep(0.0, 0.95, min(edge.x, edge.y));
		slate += vec3(0.007, 0.009, 0.010) * mod(tile.x + tile.y, 2.0);
		slate += vec3(0.030, 0.038, 0.045) * seam;

		// Extend each footprint just past the tile so a full-width wall leaves a rim.
		vec2 span = vec2(textureSize(blocked_cells, 0));
		vec2 uv = world_xz / span + 0.5;
		vec2 pad = sign(world_xz - tile) * 0.045 / span;
		float solid = max(texture(blocked_cells, uv).r, texture(blocked_cells, uv + pad).r);
		slate += vec3(0.36, 0.046, 0.022) * solid;
	}

	// Keep the light near the player while the paving slides underneath.
	vec2 offset = world_xz - player_position;
	float pool = 1.0 - smoothstep(0.0, 10.0, length(offset + vec2(1.0, 0.0)));
	slate *= mix(0.38, 1.0, pool);
	if (moving) {
		slate += vec3(0.0, 0.017, 0.020) * (1.0 - smoothstep(0.3, 2.3, length(offset)));
	}
	if (tile == hover_tile) {
		slate += vec3(0.020, 0.029, 0.033);
	}
	if (moving && tile == destination) {
		// Four inset corners leave the center of the selected tile clear.
		float half_pixel = 0.5 * max(pixel.x, pixel.y);
		float border = abs(max(local.x, local.y) - 0.405);
		float corners = smoothstep(0.22 - half_pixel, 0.22 + half_pixel, min(local.x, local.y));
		float stroke = 1.0 - smoothstep(half_pixel, 3.0 * half_pixel, border);
		slate = mix(slate, vec3(0.95, 0.56, 0.23), stroke * corners);
	}
	float contact = 1.0 - smoothstep(0.1, 0.51, length(offset));
	ALBEDO = slate * (1.0 - 0.56 * contact);
}
