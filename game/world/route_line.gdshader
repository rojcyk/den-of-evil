shader_type spatial;
render_mode unshaded, cull_disabled;

uniform vec4 tint : source_color;
uniform float progress;
uniform vec3 head;
uniform vec3 offset;

void vertex() {
	// Stack visited pairs on the leading edge. The spent triangles have zero area.
	if (UV.x <= progress) {
		VERTEX = head + offset * UV.y;
	}
}

void fragment() {
	ALBEDO = tint.rgb;
}
