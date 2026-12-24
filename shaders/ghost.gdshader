shader_type spatial;
render_mode unshaded, shadows_disabled;
// The rider's own best ride: a pale figure, half of whose dots are missing, brighter at its outline.
void fragment() {
	if (mod(floor(FRAGCOORD.x) + floor(FRAGCOORD.y), 2.0) < 0.5) discard;
	float edge = smoothstep(0.35, 0.75, 1.0 - abs(dot(NORMAL, VIEW)));
	ALBEDO = mix(vec3(0.55, 0.80, 1.0), vec3(0.95, 0.99, 1.0), edge);
}
