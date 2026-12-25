shader_type spatial;
render_mode ambient_light_disabled, specular_disabled;
// Posters of scripts/posters.gd: UV2.x is the place on the column, the custom data a number that says which covers hang there.
global uniform vec3 sun_light;
global uniform vec3 sun_dim;
global uniform float lamps;
uniform sampler2DArray covers : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform int many = 80;
uniform float shines = 0.0;             // 1: a case with a lamp behind the picture
varying flat int which;
void vertex() {
	int n = int(INSTANCE_CUSTOM.x + 0.5) * 7 + int(UV2.x + 0.5) * 11;
	which = n % many;
}
void fragment() {
	vec2 at = (vec2(float(which % 4), float((which / 4) % 4)) + clamp(UV, 0.004, 0.996)) / 4.0;
	vec3 c = texture(covers, vec3(at, float(which / 16))).rgb;
	ALBEDO = c * 0.94;
	EMISSION = c * 0.55 * shines * lamps;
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
