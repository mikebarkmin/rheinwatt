shader_type spatial;
render_mode ambient_light_disabled, specular_disabled, depth_draw_always;
// People on foot, one MultiMesh. Built and dressed by scripts/folk.gd, moved by people.gdshaderinc.
// Drawn with the see-through things though it is not: the depth pass before the picture reckons this much movement a hair differently and
// would leave holes. Hence the shadow has a shader of its own, people_shadow.gdshader.
#include "people.gdshaderinc"
global uniform vec3 sun_light;
global uniform vec3 sun_dim;
uniform vec3 tops[24] : source_color;
uniform vec3 legwear[12] : source_color;
uniform vec3 hairs[8] : source_color;
uniform vec3 skins[8] : source_color;
uniform vec3 shoes[4] : source_color;
uniform vec3 extras[8] : source_color;
varying flat vec3 tone;

void vertex() {
	Who w = who_is(COLOR, INSTANCE_CUSTOM, MODEL_MATRIX);
	ivec4 c = ivec4(COLOR + 0.5);
	int t = int(UV.x + 0.5), bone = int(UV.y + 0.5);
	vec3 top = tops[c.r & 31], low = legwear[(c.r >> 5) & 15], skin = skins[(c.g >> 3) & 7], extra = extras[(c.g >> 8) & 7];
	bool bare = (w.flags & 8) != 0;
	tone = t == 0 ? top : t == 1 ? low : t == 2 ? skin : t == 3 ? hairs[c.g & 7] : t == 4 ? shoes[(c.g >> 6) & 3] : t == 5 ? (bare ? skin : top) : t == 6 ? extra : t == 7 ? vec3(0.93, 0.92, 0.89)
		: t == 8 ? vec3(0.022, 0.016, 0.035) : t == 9 ? (UV2.x > 0.5 ? vec3(0.70, 0.045, 0.05) : skin * vec3(0.92, 0.58, 0.55)) : t == 11 ? vec3(0.24, 0.10, 0.045) : t == 12 ? vec3(0.42, 0.46, 0.54) : t == 13 ? mix(top, extra, 0.65) * 0.85 : vec3(0.05, 0.055, 0.08);
	if (t == 10) tone = w.lower == 0 || w.lower >= 4 && w.lower != 6 ? low : bare ? skin : low * 0.45;
	if (shown(w, UV2)) {
		vec3 p = posed(w, pressed(w, UV2, VERTEX), bone);
		NORMAL = normalize(posed(w, pressed(w, UV2, VERTEX) + NORMAL * 0.004, bone) - p);
		VERTEX = p;
	} else VERTEX = vec3(0.0, 0.3, 0.0);
}
void fragment() { ALBEDO = tone; ALPHA = 1.0; }
void light() {
	if (!LIGHT_IS_DIRECTIONAL) {
		float a = ATTENUATION * max(dot(NORMAL, LIGHT) * 0.7 + 0.3, 0.0);
		DIFFUSE_LIGHT += LIGHT_COLOR * 0.25 * (smoothstep(0.10, 0.16, a) + 1.1 * smoothstep(0.30, 0.38, a) + 0.4 * a);
	} else {
		float lit = smoothstep(0.065, 0.095, dot(NORMAL, LIGHT)) * smoothstep(0.42, 0.58, ATTENUATION);
		DIFFUSE_LIGHT += mix(vec3(0.50, 0.52, 0.80) * sun_dim, vec3(1.0, 0.985, 0.94) * sun_light, lit);
	}
}
