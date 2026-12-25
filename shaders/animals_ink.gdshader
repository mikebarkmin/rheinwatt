shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled, depth_draw_always;
// Ink outline of animals.gdshader.
#include "animals.gdshaderinc"
uniform float wide = 1.0;
void vertex() {
	int t = int(UV.x + 0.5), part = int(UV.y + 0.5);
	if (part == 1 && t == 4 || part == 4 || part == 5 || !shown(part, INSTANCE_CUSTOM)) POSITION = vec4(2.0, 2.0, 2.0, 1.0);
	else {
		vec3 p = posed(VERTEX, part, INSTANCE_CUSTOM, TIME);
		vec3 m = posed(VERTEX + NORMAL * 0.004, part, INSTANCE_CUSTOM, TIME) - p;
		vec4 v = MODELVIEW_MATRIX * vec4(p, 1.0);
		vec4 c = PROJECTION_MATRIX * v;
		vec2 n = normalize((MODELVIEW_NORMAL_MATRIX * m).xy + vec2(1e-5)) * vec2(1.0, sign(PROJECTION_MATRIX[1][1]));
		c.xy += n * 1.4 * wide * clamp(12.0 / max(-v.z, 0.1), 0.25, 1.0) * 2.0 / vec2(720.0 * VIEWPORT_SIZE.x / VIEWPORT_SIZE.y, 720.0) * c.w;
		POSITION = c;
	}
}
void fragment() { ALBEDO = vec3(0.09, 0.08, 0.17); ALPHA = 1.0; }
