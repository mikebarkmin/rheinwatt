shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled;
// Ink outline: back faces pushed outwards by a width in screen pixels (at 720p).
uniform float px = 2.2;
uniform bool welded = false;    // CAD meshes: CUSTOM0 holds a normal that has no gaps at hard edges
uniform float behind = 0.0;       // metres further away, so that creases in skin and cloth stay clean
uniform vec4 ink : source_color = vec4(0.09, 0.08, 0.17, 1.0);
void vertex() {
	vec4 v = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	vec4 c = PROJECTION_MATRIX * v;
	vec3 out_dir = welded ? CUSTOM0.xyz : NORMAL;
	vec2 n = normalize((MODELVIEW_NORMAL_MATRIX * out_dir).xy + vec2(1e-5));
	float w = px * clamp(14.0 / max(-v.z, 0.1), 0.3, 1.0);
	c.xy += n * w * 2.0 / vec2(720.0 * VIEWPORT_SIZE.x / VIEWPORT_SIZE.y, 720.0) * c.w;
	vec4 deep = PROJECTION_MATRIX * (v - vec4(0.0, 0.0, behind, 0.0));
	c.z = deep.z / deep.w * c.w;
	POSITION = c;
}
void fragment() { ALBEDO = ink.rgb; }
