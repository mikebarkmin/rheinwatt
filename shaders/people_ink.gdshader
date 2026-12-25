shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled, depth_draw_always;
// Ink outline of people.gdshader. Eyes and mouth are flat and have none.
#include "people.gdshaderinc"
void vertex() {
	Who w = who_is(COLOR, INSTANCE_CUSTOM, MODEL_MATRIX);
	int t = int(UV.x + 0.5), bone = int(UV.y + 0.5);
	bool flat_part = bone == 5 && (t == 7 || t == 8 || t == 9) && UV2.x < 0.5;
	if (flat_part || !shown(w, UV2)) POSITION = vec4(2.0, 2.0, 2.0, 1.0);
	else {
		vec3 p = posed(w, pressed(w, UV2, VERTEX), bone);
		vec3 m = posed(w, pressed(w, UV2, VERTEX) + NORMAL * 0.004, bone) - p;
		vec4 v = MODELVIEW_MATRIX * vec4(p, 1.0);
		vec4 c = PROJECTION_MATRIX * v;
		vec2 n = normalize((MODELVIEW_NORMAL_MATRIX * m).xy + vec2(1e-5)) * vec2(1.0, sign(PROJECTION_MATRIX[1][1]));
		c.xy += n * (bone == 5 ? 1.0 : 1.5) * clamp(14.0 / max(-v.z, 0.1), 0.3, 1.0) * 2.0 / vec2(720.0 * VIEWPORT_SIZE.x / VIEWPORT_SIZE.y, 720.0) * c.w;
		POSITION = c;
	}
}
void fragment() { ALBEDO = vec3(0.09, 0.08, 0.17); ALPHA = 1.0; }
