shader_type spatial;
render_mode unshaded, cull_disabled;
// Only for the shadow of animals.gdshader.
#include "animals.gdshaderinc"
void vertex() {
	int part = int(UV.y + 0.5);
	VERTEX = shown(part, INSTANCE_CUSTOM) ? posed(VERTEX, part, INSTANCE_CUSTOM, TIME) : vec3(0.0, hip, 0.0);
}
