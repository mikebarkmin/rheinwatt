shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled;
// Ink outline: back faces pushed outwards by a width in screen pixels (at 720p).
uniform float px = 2.2;
uniform bool welded = false;    // CAD meshes: CUSTOM0 holds a normal that has no gaps at hard edges
uniform float behind = 0.0;       // metres further away, so that creases in skin and cloth stay clean
uniform vec4 ink : source_color = vec4(0.09, 0.08, 0.17, 1.0);
uniform float loose = 0.0;      // hanging hair: how far its tips fly, in metres
uniform float beat = 0.0;       // where the wave that runs down the hair is
vec3 blown(vec3 p) {           // from the knot outwards; it rises at least as much as it goes aside, so it stays off the shoulders
	float far = max(length(p) - 0.07, 0.0);
	float side = sin(beat - far * 16.0);
	float lift = abs(side) + 0.35 * (1.0 + sin(beat * 0.6 - far * 11.0));
	return p + loose * min(far * far * 30.0, 1.0) * vec3(side, lift * 0.75, lift * 0.65);
}
void vertex() {
	vec4 v = MODELVIEW_MATRIX * vec4(loose > 0.0 ? blown(VERTEX) : VERTEX, 1.0);
	vec4 c = PROJECTION_MATRIX * v;
	vec3 out_dir = welded ? CUSTOM0.xyz : NORMAL;
	vec2 n = normalize((MODELVIEW_NORMAL_MATRIX * out_dir).xy + vec2(1e-5)) * vec2(1.0, sign(PROJECTION_MATRIX[1][1]));      // the picture may be drawn upside down
	float w = px * clamp(14.0 / max(-v.z, 0.1), 0.3, 1.0);
	c.xy += n * w * 2.0 / vec2(720.0 * VIEWPORT_SIZE.x / VIEWPORT_SIZE.y, 720.0) * c.w;
	vec4 deep = PROJECTION_MATRIX * (v - vec4(0.0, 0.0, behind, 0.0));
	c.z = deep.z / deep.w * c.w;
	POSITION = c;
}
void fragment() { ALBEDO = ink.rgb; }
