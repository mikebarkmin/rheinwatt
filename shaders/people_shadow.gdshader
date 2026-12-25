shader_type spatial;
render_mode unshaded;
// Only for the shadow of people.gdshader.
#include "people.gdshaderinc"
void vertex() {
	Who w = who_is(COLOR, INSTANCE_CUSTOM, MODEL_MATRIX);
	VERTEX = shown(w, UV2) ? posed(w, pressed(w, UV2, VERTEX), int(UV.y + 0.5)) : vec3(0.0, 0.3, 0.0);
}
