shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled;
// The ink outline of trees, see tree.gdshader and ink.gdshader. Twigs and single leaves have none.
uniform float px = 2.2;
uniform bool evergreen = false;
uniform float early = 1.0;
uniform float clear = 0.0;
global uniform float bare;
global uniform float spring;
varying flat float part;
void vertex() {
	part = floor(UV.x + 0.5);
	float luck = COLOR.a;
	vec3 p = VERTEX;
	if (part == 2.0 || part == 3.0 || part == 5.0 || part == 4.0 && !evergreen && bare < 0.5 || part < 0.5 && !evergreen && bare > 0.5) p = vec3(0.0, 1.0, 0.0);
	else {
		float h = max(p.y - 1.5, 0.0);
		p.xz += vec2(sin(TIME * 1.1 + luck * 40.0 + p.y * 0.35), cos(TIME * 0.9 + luck * 31.0 + p.y * 0.3)) * h * 0.007;
		if (part < 0.5 && !evergreen) p -= NORMAL * (1.0 - early) * spring * 0.55;
	}
	vec4 v = MODELVIEW_MATRIX * vec4(p, 1.0);
	vec4 c = PROJECTION_MATRIX * v;
	vec2 n = normalize((MODELVIEW_NORMAL_MATRIX * NORMAL).xy + vec2(1e-5));
	float w = (part < 0.5 ? px : px * 0.6) * clamp(14.0 / max(-v.z, 0.1), 0.3, 1.0);
	c.xy += n * w * 2.0 / vec2(720.0 * VIEWPORT_SIZE.x / VIEWPORT_SIZE.y, 720.0) * c.w;
	POSITION = c;
}
void fragment() {
	if (length(VERTEX) < (part > 0.5 ? min(clear, 2.4) : clear) + 1.5) discard;
	ALBEDO = vec3(0.09, 0.08, 0.17);
}
