#include "res://game/world/horizon.gdshaderinc"

uniform vec2 player_position;
uniform float roughness;

varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 world_xz = world.xz;
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	ALBEDO = COLOR.rgb;
	ROUGHNESS = roughness;
	METALLIC = 0.0;
	SPECULAR = 0.5;
	FOG = vec4(horizon_color.rgb, horizon_fade(world_xz - player_position));
}
