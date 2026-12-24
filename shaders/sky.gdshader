shader_type sky;
global uniform vec3 haze;
global uniform vec3 zenith;
global uniform vec3 sun_light;
global uniform float lamps;

float hash(vec3 p) { return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5); }
void sky() {
	float y = clamp(EYEDIR.y, 0.0, 1.0);
	vec3 c = mix(haze, zenith, pow(smoothstep(0.0, 0.62, y), 0.75));
	if (LIGHT0_ENABLED) {
		float to = dot(EYEDIR, LIGHT0_DIRECTION);
		float night = step(0.95, lamps);
		float low = 1.0 - smoothstep(0.30, 0.55, LIGHT0_DIRECTION.y);       // at midday the sky stays plain
		c += (1.0 - night) * low * sun_light * vec3(0.30, 0.20, 0.08) * smoothstep(0.80, 1.0, to);
		float disc = smoothstep(0.99925, 0.99945, to);
		c = mix(c, night > 0.5 ? vec3(0.93, 0.95, 1.0) : vec3(1.0, 0.96, 0.80), disc * max(night, low));
		if (lamps > 0.6) {                    // stars
			vec3 p = EYEDIR * 95.0;
			vec3 cell = floor(p);
			float luck = hash(cell);
			float far = length(fract(p) - 0.5);
			c += vec3(0.9, 0.95, 1.0) * step(0.985, luck) * smoothstep(0.24, 0.06, far) * smoothstep(0.06, 0.35, y) * (lamps - 0.6) * 2.5 * (1.0 - disc);
		}
	}
	COLOR = c;
}
