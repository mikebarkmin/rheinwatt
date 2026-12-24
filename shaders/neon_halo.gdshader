shader_type spatial;
render_mode unshaded, blend_add, cull_back, shadows_disabled, fog_disabled, depth_draw_never;
// The light in the air round a neon tube: a wider tube that fades towards its edge. None by day; it grows with the distance, so that it is seen from afar.
global uniform float lamps;
uniform vec3 tint : source_color = vec3(1.0);
varying float power;
void vertex() {
	float far = length((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
	power = mix(0.0, 0.42, smoothstep(0.2, 0.45, lamps)) * (1.0 - smoothstep(110.0, 180.0, far));
	VERTEX += NORMAL * clamp(far * 0.0030 - 0.008, 0.0, 0.08);
}
void fragment() { ALBEDO = tint * power * pow(clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 3.2); }
