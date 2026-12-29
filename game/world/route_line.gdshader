shader_type spatial;
render_mode unshaded, cull_disabled;
#include "res://game/world/horizon.gdshaderinc"

uniform vec4 tint : source_color;
uniform float progress;
uniform vec3 head;
uniform vec3 offset;
varying vec3 world;

void vertex() {
	// Stack visited pairs on the leading edge. The spent triangles have zero area.
	if (UV.x <= progress) {
		VERTEX = head + offset * UV.y;
	}
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	ALBEDO = mix(tint.rgb, horizon_color.rgb, horizon_fade(world.xz - head.xz));
}
