// The promenade by the Rhine: bands of pale and of blue-grey stone that run along the river in waves. p: city metres. Needs hash().
vec3 waves(vec2 p) {
	float along = dot(p, vec2(-0.26, 0.966));
	float across = dot(p, vec2(0.966, 0.26)) + 0.85 * sin(along * 0.62) + 0.25 * sin(along * 0.21 + 1.0);
	float band = abs(fract(across / 3.4) - 0.5) * 2.0;
	float soft = clamp(fwidth(across) * 0.8, 0.02, 1.0);
	float dark = smoothstep(0.5 - soft, 0.5 + soft, band);
	vec3 c = mix(vec3(0.87, 0.83, 0.75), vec3(0.52, 0.58, 0.66), dark * mix(1.0, 0.8, soft));
	vec2 cell = vec2(across * 4.0, along * 4.0);
	float close = 1.0 - smoothstep(0.10, 0.35, fwidth(cell.y));
	return c * (1.0 + (hash(floor(cell)) - 0.5) * 0.10 * close);
}
