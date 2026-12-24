shader_type spatial;
render_mode ambient_light_disabled, specular_disabled;
// A sheet of water at its own level. COLOR.r: 1 at the shore, .g: 1 in a treatment works (dark and still), .b: 1 on lakes and basins (calm).
global uniform vec3 sun_light;
global uniform vec3 sun_dim;
uniform vec3 shade = vec3(0.62, 0.68, 0.86);
varying vec2 at;

float hash(vec2 p) { p = mod(p, 1024.0); return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5); }
float vn(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
void vertex() { at = UV; }
void fragment() {
	float calm = COLOR.b;
	vec2 flow = at * vec2(0.10, 0.16) + TIME * vec2(0.05, 0.03) * (1.0 - 0.7 * calm);
	float swell = vn(flow * 1.3) * 0.6 + vn(flow * 4.0 - TIME * 0.12) * 0.4;
	vec3 sea = mix(vec3(0.075, 0.32, 0.60), vec3(0.12, 0.45, 0.72), smoothstep(0.47, 0.50, swell));
	sea = mix(sea, mix(vec3(0.08, 0.34, 0.50), vec3(0.13, 0.44, 0.58), smoothstep(0.47, 0.50, swell)), calm);
	float shoal = COLOR.r + (vn(at * 0.9 + TIME * 0.1) - 0.5) * 0.35;
	sea = mix(sea, sea * 1.18 + vec3(0.03, 0.06, 0.03), smoothstep(0.42, 0.46, shoal));
	float glint = smoothstep(0.70, 0.73, vn(vec2(at.x * 0.5, at.y * 1.6) + TIME * vec2(0.25, 0.1)) * 0.7 + vn(at * 1.9 - TIME * 0.2) * 0.3);
	sea += vec3(0.45) * glint * (1.0 - 0.75 * calm);
	vec3 murk = mix(vec3(0.10, 0.13, 0.13), vec3(0.14, 0.19, 0.18), smoothstep(0.47, 0.50, vn(at * 0.25)));
	ALBEDO = mix(sea, murk, step(0.5, COLOR.g));
	ROUGHNESS = 1.0;
}
void light() {
	if (!LIGHT_IS_DIRECTIONAL) {       // street lamps and the bicycle's own: a warm pool with a soft edge in two steps
		float a = ATTENUATION * max(dot(NORMAL, LIGHT) * 0.7 + 0.3, 0.0);
		DIFFUSE_LIGHT += LIGHT_COLOR * 0.25 * (smoothstep(0.10, 0.16, a) + 1.1 * smoothstep(0.30, 0.38, a) + 0.4 * a);
	} else {
		DIFFUSE_LIGHT += mix(shade * sun_dim, vec3(1.0, 0.985, 0.94) * sun_light, smoothstep(0.42, 0.58, ATTENUATION));
	}
}
