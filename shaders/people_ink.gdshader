shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled;
// Ink outline of people.gdshader.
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
	vec4 v = MODELVIEW_MATRIX * vec4(stepped(VERTEX, UV.y, INSTANCE_CUSTOM), 1.0);
	vec4 c = PROJECTION_MATRIX * v;
	vec2 n = normalize((MODELVIEW_NORMAL_MATRIX * NORMAL).xy + vec2(1e-5));
	c.xy += n * 1.6 * clamp(14.0 / max(-v.z, 0.1), 0.3, 1.0) * 2.0 / vec2(720.0 * VIEWPORT_SIZE.x / VIEWPORT_SIZE.y, 720.0) * c.w;
	POSITION = c;
}
void fragment() { ALBEDO = vec3(0.09, 0.08, 0.17); }
