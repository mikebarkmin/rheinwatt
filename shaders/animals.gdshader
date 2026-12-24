shader_type spatial;
render_mode ambient_light_disabled, specular_disabled, depth_draw_always;
// Animals, one MultiMesh for each kind. Drawn late for the same reason as people.gdshader. Instance colour: which colouring, seed of the spots, feet in the water
#include "animals.gdshaderinc"
global uniform vec3 sun_light;
global uniform vec3 sun_dim;
uniform vec3 tones[24] : source_color;
uniform float patch_size;
varying flat vec3 tone;
varying flat vec3 spot;
varying flat float seed;
varying vec3 at;

void vertex() {
	int t = int(UV.x + 0.5), part = int(UV.y + 0.5), look = int(COLOR.r + 0.5) * 8;
	tone = tones[look + t];
	spot = t < 2 && patch_size > 0.0 ? tones[look + 2] : tone;
	seed = COLOR.g;
	at = VERTEX;
	if (shown(part, INSTANCE_CUSTOM)) {
		vec3 p = posed(VERTEX, part, INSTANCE_CUSTOM, TIME);
		NORMAL = normalize(posed(VERTEX + NORMAL * 0.004, part, INSTANCE_CUSTOM, TIME) - p);
		VERTEX = p;
	} else VERTEX = vec3(0.0, hip, 0.0);
}
float blot(vec3 p) { return sin(p.x * 2.3 + seed) * sin(p.y * 2.9 + seed * 1.7) + sin(p.z * 2.6 + seed * 2.3 + p.y) * 0.9 + 0.5 * sin(p.z * 4.1 - p.y * 3.0 + p.x * 2.0 + seed); }
void fragment() {
	ALBEDO = patch_size > 0.0 && blot(at * patch_size) > 0.15 ? spot : tone;
	ALPHA = 1.0;
}
void light() {
	if (!LIGHT_IS_DIRECTIONAL) {
		float a = ATTENUATION * max(dot(NORMAL, LIGHT) * 0.7 + 0.3, 0.0);
		DIFFUSE_LIGHT += LIGHT_COLOR * 0.25 * (smoothstep(0.10, 0.16, a) + 1.1 * smoothstep(0.30, 0.38, a) + 0.4 * a);
	} else {
		float lit = smoothstep(0.065, 0.095, dot(NORMAL, LIGHT)) * smoothstep(0.42, 0.58, ATTENUATION);
		DIFFUSE_LIGHT += mix(vec3(0.50, 0.52, 0.80) * sun_dim, vec3(1.0, 0.985, 0.94) * sun_light, lit);
	}
}
