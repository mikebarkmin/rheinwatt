shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
// Overhead wires: ribbons that always face the camera and never get thinner than a pixel, so they do not flicker.
// NORMAL holds the direction of the wire, UV.x the side (-1, 1), UV.y the thickness in metres.
void vertex() {
	vec3 v = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 along = mat3(MODELVIEW_MATRIX) * NORMAL;
	vec3 side = normalize(cross(along, v) + vec3(1e-6));
	v += side * UV.x * max(UV.y * 0.5, length(v) * 0.75 / VIEWPORT_SIZE.y);
	POSITION = PROJECTION_MATRIX * vec4(v, 1.0);
	VERTEX = v;
}
void fragment() { ALBEDO = vec3(0.13, 0.13, 0.22); }
