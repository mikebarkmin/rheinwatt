shader_type spatial;
render_mode unshaded, shadows_disabled;
// A neon tube: its colour by day, a little paler inside after dark.
global uniform float lamps;
global uniform vec3 sun_light;
uniform vec3 tint : source_color = vec3(1.0);
void fragment() {
	float on = smoothstep(0.2, 0.42, lamps);
	float mid = pow(clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 3.0);
	ALBEDO = mix(tint * (0.65 + 0.35 * sun_light), tint * 0.85, on);
	ALBEDO = mix(ALBEDO, vec3(1.0), mid * (0.15 + 0.15 * on));
}
