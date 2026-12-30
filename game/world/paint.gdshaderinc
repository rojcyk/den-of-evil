#include "res://game/world/finish.gdshaderinc"

varying vec3 local_position;
varying vec3 local_normal;
global uniform float cel_strength;

// Keep three broad planes in the painted fill, even in a room without
// sunlight. Match the direction of Sunlight in world space, not the camera.
vec3 cel_paint(vec3 color, vec3 world_normal) {
	float facing = dot(world_normal, vec3(-0.375, 0.848, 0.375));
	vec3 tone = mix(vec3(0.46, 0.58, 0.76), vec3(1.14, 1.12, 1.08), smoothstep(-0.08, -0.02, facing));
	tone = mix(tone, vec3(1.68, 1.54, 1.36), smoothstep(0.54, 0.60, facing));
	return color * mix(vec3(1.0), tone, cel_strength);
}

#ifndef PLAYER_SURFACE
#include "res://game/world/horizon.gdshaderinc"
uniform vec2 player_position;
global uniform float light_bloom;
instance uniform bool lantern_glass : instance_index(4) = false;
// Solid-colour materials supply an opaque swatch in place of vertex paint.
uniform vec4 base_color : source_color = vec4(0.0);
instance uniform bool wall_cutaway : instance_index(1) = false;
// Pausable clock, height in metres and the energy of the local flame.
instance uniform vec3 flame : instance_index(2) = vec3(0.0);
instance uniform bool has_embers : instance_index(3) = false;
uniform float wind_phase;
instance uniform vec2 tree_bend : instance_index(5) = vec2(0.0);

varying vec2 world_xz;
#endif

void vertex() {
	// Keep the grain on the model when a door swings or a wall cuts away.
	local_position = VERTEX;
	local_normal = NORMAL;
#ifndef PLAYER_SURFACE
	if (base_color.a > 0.0) {
		COLOR = base_color;
	}
	if (tree_bend.y > 0.0) {
		// Sample both waves at the trunk so nearby crowns move together.
		vec2 trunk = MODEL_MATRIX[3].xz;
		float breeze = 0.6 * sin(5.0 * wind_phase - dot(trunk, vec2(0.16, -0.12)))
				+ 0.4 * sin(8.0 * wind_phase - dot(trunk, vec2(0.34, -0.17)));
		// Undo the placement's quarter turn to keep a common world direction.
		vec3 wind = vec3(0.8, 0.0, -0.6) * mat3(MODEL_MATRIX);
		float height = max(VERTEX.y - tree_bend.x, 0.0);
		VERTEX.xz += wind.xz * (height * height * tree_bend.y * breeze);
	}
	// UV2 stores the distance up each tongue and its individual phase.
	// Keep the bases fixed on the wick or embers while the tips curl.
	if (flame.y > 0.0 && flame.z == 0.0) {
		// Leave wax and wicks intact. Only the firebox has painted embers.
		if (UV2.y > 0.0) {
			VERTEX = vec3(0.0);
		} else if (has_embers && VERTEX.y < flame.y) {
			COLOR.rg = min(COLOR.rg, COLOR.b * vec2(1.6, 1.3));
		}
	} else if (flame.y > 0.0 && UV2.y > 0.0) {
		float rise = UV2.x;
		float phase = UV2.y * TAU;
		float drift = sin(6.7 * flame.x + phase - 2.0 * rise);
		float flutter = sin(17.3 * flame.x + 3.0 * phase - 3.5 * rise);
		float lift = 0.18 * sin(12.1 * flame.x + phase) + 0.09 * flutter + 0.5 * (flame.z - 1.0);
		VERTEX.xz += flame.y * rise * rise * vec2(0.17 * drift + 0.08 * flutter, 0.1 * flutter);
		VERTEX.y += flame.y * rise * lift;
		COLOR.rgb *= vec3(1.0, flame.z + 0.18 * flutter, flame.z);
	}
	// Preserve the stone footing and compress the courses above it to a
	// narrow cap. Keep their order so overlapping top surfaces don't fight.
	if (wall_cutaway && !IN_SHADOW_PASS && VERTEX.y > 0.32) {
		VERTEX.y = 0.32 + (VERTEX.y - 0.32) * 0.03;
	}
	world_xz = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
#endif
}

void fragment() {
	// Choose the plane after interpolation. Blending projections across a
	// smooth triangle stretches the pixels into streaks on rounded surfaces.
	vec3 axis = abs(local_normal);
	vec2 surface_position = axis.x > axis.z ? local_position.zy : local_position.xy;
	if (axis.y > max(axis.x, axis.z)) {
		surface_position = local_position.xz;
	}
	vec3 color = finish_prop(COLOR, surface_position, UV);
	bool luminous = false;
#ifndef PLAYER_SURFACE
	bool fire = flame.y > 0.0 && flame.z > 0.0 && UV2.y > 0.0;
	luminous = fire || (lantern_glass && COLOR.r > 0.64 && COLOR.g > 0.4 && COLOR.b < 0.205);
#endif
	if (cel_strength > 0.0 && !luminous) {
		color = cel_paint(color, mat3(INV_VIEW_MATRIX) * NORMAL);
	}
	float fade = 0.0;
#ifndef PLAYER_SURFACE
	fade = horizon_fade(world_xz - player_position);
	vec3 emission = fire ? color : color * paint_fill();
	if (light_bloom > 0.0 && luminous) {
		emission += vec3(4.8, fire ? 1.45 : 1.85, 0.38) * light_bloom * (fire ? flame.z : 1.0);
	}
	EMISSION = mix(emission, horizon_color.rgb, fade);
#else
	EMISSION = color * paint_fill();
#endif
	ALBEDO = color * (1.0 - fade);
}
