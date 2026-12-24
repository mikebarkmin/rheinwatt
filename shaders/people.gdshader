shader_type spatial;
render_mode ambient_light_disabled, specular_disabled;
// People on foot, one MultiMesh. UV.x: 0 shirt, 1 trousers, 2 skin, 3 hair, 4 shoes. UV.y: 1, 2 legs, 3, 4 arms.
// Instance colour: the shirt. Custom: phase of the step, how far they step out, luck for the trousers, luck for skin and hair.
global uniform vec3 sun_light;
global uniform vec3 sun_dim;
varying flat vec3 tone;

const vec3 CLOTH[6] = vec3[](vec3(0.03, 0.05, 0.13), vec3(0.10, 0.16, 0.32), vec3(0.05, 0.05, 0.06), vec3(0.42, 0.33, 0.22), vec3(0.23, 0.25, 0.29), vec3(0.62, 0.60, 0.55));
const vec3 HAIR[5] = vec3[](vec3(0.03, 0.02, 0.02), vec3(0.13, 0.06, 0.03), vec3(0.30, 0.15, 0.05), vec3(0.62, 0.42, 0.16), vec3(0.45, 0.45, 0.46));
const vec3 SKIN[4] = vec3[](vec3(0.92, 0.62, 0.44), vec3(0.85, 0.50, 0.32), vec3(0.48, 0.24, 0.13), vec3(0.95, 0.68, 0.52));

vec3 stepped(vec3 p, float part, vec4 who) {
	if (part < 0.5) return p + vec3(0.0, abs(cos(who.x)) * 0.025 * who.y, 0.0);
	float side = mod(part, 2.0) > 0.5 ? 1.0 : -1.0;
	bool leg = part < 2.5;
	float swing = sin(who.x) * side * (leg ? 0.42 : -0.34) * who.y;
	if (leg && p.y < 0.47) {          // the knee of the leg that comes forward bends
		float bend = max(cos(who.x) * side, 0.0) * 0.75 * who.y;
		vec2 q = vec2(p.y - 0.47, p.z);
		p.yz = vec2(0.47, 0.0) + vec2(q.x * cos(bend) - q.y * sin(bend), -q.x * sin(bend) + q.y * cos(bend));
	}
	vec2 hip = vec2(leg ? 0.88 : 1.38, 0.0);
	vec2 q = p.yz - hip;
	p.yz = hip + vec2(q.x * cos(swing) - q.y * sin(swing), q.x * sin(swing) + q.y * cos(swing));
	return p;
}
void vertex() {
	int part = int(UV.x + 0.5);
	tone = COLOR.rgb;
	if (part == 1) tone = CLOTH[int(INSTANCE_CUSTOM.z * 5.99)];
	if (part == 2) tone = SKIN[int(INSTANCE_CUSTOM.w * 3.99)];
	if (part == 3) tone = HAIR[int(fract(INSTANCE_CUSTOM.w * 7.3) * 4.99)];
	if (part == 4) tone = INSTANCE_CUSTOM.z > 0.5 ? vec3(0.75) : vec3(0.05, 0.05, 0.08);
	VERTEX = stepped(VERTEX, UV.y, INSTANCE_CUSTOM);
}
void fragment() { ALBEDO = tone; }
void light() {
	if (!LIGHT_IS_DIRECTIONAL) {
		float a = ATTENUATION * max(dot(NORMAL, LIGHT) * 0.7 + 0.3, 0.0);
		DIFFUSE_LIGHT += LIGHT_COLOR * 0.25 * (smoothstep(0.10, 0.16, a) + 1.1 * smoothstep(0.30, 0.38, a) + 0.4 * a);
	} else {
		float lit = smoothstep(0.065, 0.095, dot(NORMAL, LIGHT)) * smoothstep(0.42, 0.58, ATTENUATION);
		DIFFUSE_LIGHT += mix(vec3(0.50, 0.52, 0.80) * sun_dim, vec3(1.0, 0.985, 0.94) * sun_light, lit);
	}
}
