shader_type spatial;
render_mode ambient_light_disabled, specular_disabled, cull_disabled, shadows_disabled;
// Sunglasses: darker towards the top, with two slanting glints on each side. The eyes show through a little.
uniform vec4 col : source_color = vec4(0.23, 0.18, 0.48, 1.0);
global uniform vec3 sun_light;
global uniform vec3 sun_dim;
uniform vec3 shade = vec3(0.62, 0.62, 0.85);
varying vec3 local;

void vertex() { local = VERTEX; }
void fragment() {
	vec2 p = vec2(local.x - sign(local.x) * 0.06, local.y + 0.017) * 1000.0;      // from the middle of each lens, in mm
	float high = smoothstep(-34.0, 26.0, p.y + 5.0 * sin(p.x * 0.05));
	float d = p.x * 0.80 + p.y * 0.60;
	float w = fwidth(d) + 0.01;
	float glint = smoothstep(-w, w, 6.0 - abs(d - 4.0)) + smoothstep(-w, w, 1.8 - abs(d - 15.0));
	glint *= smoothstep(-24.0, -10.0, p.y);
	ALBEDO = mix(mix(min(col.rgb * 1.5 + 0.10, vec3(1.0)), col.rgb * 0.75, high), vec3(1.0), glint * 0.55);
	ALPHA = mix(0.66, 0.90, high) + glint * 0.08;
	ROUGHNESS = 1.0;
}
void light() {
	if (!LIGHT_IS_DIRECTIONAL) {       // street lamps and the bicycle's own: a warm pool with a soft edge in two steps
		float a = ATTENUATION * max(dot(NORMAL, LIGHT) * 0.7 + 0.3, 0.0);
		DIFFUSE_LIGHT += LIGHT_COLOR * 0.25 * (smoothstep(0.10, 0.16, a) + 1.1 * smoothstep(0.30, 0.38, a) + 0.4 * a);
	} else {
		float lit = smoothstep(0.42, 0.58, ATTENUATION);
		DIFFUSE_LIGHT += mix(shade * sun_dim, vec3(1.0, 0.985, 0.94) * sun_light, lit);
	}
}
