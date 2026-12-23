shader_type sky;
void sky() {
	float y = clamp(EYEDIR.y, 0.0, 1.0);
	COLOR = mix(vec3(0.50, 0.82, 0.95), vec3(0.045, 0.24, 0.72), pow(smoothstep(0.0, 0.62, y), 0.75));
}
