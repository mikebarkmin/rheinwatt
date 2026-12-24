shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, fog_disabled, depth_draw_never;
// The glow round a bicycle lamp. The lamp shines along -z of its node, so one sees it only from that side. Stays visible from afar.
global uniform float lamps;
uniform vec3 tint : source_color = vec3(1.0);
varying float power;
void vertex() {
	vec4 mid = MODELVIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0);
	vec3 way = normalize((MODELVIEW_MATRIX * vec4(0.0, 0.0, -1.0, 0.0)).xyz);
	float far = length(mid.xyz);
	power = smoothstep(0.2, 0.45, lamps) * smoothstep(0.1, 0.6, dot(way, -mid.xyz / far)) * (1.0 - smoothstep(120.0, 200.0, far));
	mid.xyz *= 1.0 - 0.04 / max(far, 0.1);            // just in front of the lens
	mid.xy += VERTEX.xy * max(0.15, far * 0.013) * step(0.001, power);
	POSITION = PROJECTION_MATRIX * mid;
}
void fragment() {
	float r = length(UV - 0.5) * 2.0;
	ALBEDO = tint * power * (0.75 * pow(max(1.0 - r, 0.0), 2.0) + 0.6 * (1.0 - smoothstep(0.12, 0.26, r)));
}
