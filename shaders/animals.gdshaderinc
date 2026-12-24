// Animals of scripts/fauna.gd. UV: tone, part (0 body, 1 head, 2 and 3 legs, 4 and 5 wings, 6 folded wings, 7 tail).
// Custom: phase, what it does (0 stands and feeds, 1 swims, 2 flies, 3 glides), how far the legs swing, how much it feeds (below 0: turns the head)
uniform vec2 neck;
uniform float hip;
uniform float down;
uniform float flap;

vec2 turned(vec2 q, float a) { float c = cos(a), s = sin(a); return vec2(q.x * c - q.y * s, q.x * s + q.y * c); }
bool shown(int part, vec4 own) {
	bool flies = own.y > 1.5;
	if (part == 4 || part == 5) return flies;
	if (part == 6) return !flies;
	if (part == 2 || part == 3) return own.y < 0.5;
	return true;
}
vec3 posed(vec3 p, int part, vec4 own, float now) {
	float t = now + own.x * 11.0;
	if (part == 1 && own.y > 1.5) p.yz = neck + turned(p.yz - neck, hip > 0.15 ? -1.15 : -0.35);      // stretched in flight
	else if (part == 1) {
		if (own.w > 0.0) {                        // down to the grass for a while, then up to look around
			float feeds = own.w * smoothstep(-0.35, 0.1, sin(t * 0.23) + 0.35 * sin(t * 0.61));
			p.yz = neck + turned(p.yz - neck, -(down * feeds + 0.06 * sin(t * 5.0) * feeds));
			p.xz = vec2(0.0, neck.y) + turned(p.xz - vec2(0.0, neck.y), (1.0 - feeds) * 0.6 * sin(t * 0.37));
		} else p.xz = vec2(0.0, neck.y) + turned(p.xz - vec2(0.0, neck.y), own.w == 0.0 ? 0.35 * sin(t * 0.37) : -own.w - 2.0);
		if (own.z > 0.05 && own.y < 0.5) p.z += 0.03 * neck.x * sin(own.x * 2.0) * own.z;
	} else if (part == 2 || part == 3) {
		p.yz = vec2(hip, 0.0) + turned(p.yz - vec2(hip, 0.0), 0.0);
		float far = clamp((hip - p.y) / max(hip, 0.01), 0.0, 1.0);
		float s = sin(own.x + (part == 2 ? 0.0 : PI)) * own.z;
		p.z -= far * hip * 0.55 * s;
		p.y += far * hip * 0.18 * max(cos(own.x + (part == 2 ? 0.0 : PI)), 0.0) * own.z;
	} else if (part == 4 || part == 5) {
		float side = part == 4 ? -1.0 : 1.0;
		float beat = own.y > 2.5 ? smoothstep(0.5, 0.8, sin(t * 0.5)) : 1.0;
		float a = 0.10 + beat * 0.85 * sin(t * flap * 6.2832);
		float x = abs(p.x);
		p.xy = vec2(side * x * cos(a * 0.8), p.y + x * sin(a) + (own.y > 2.5 ? -0.25 * x * x : 0.0));
	} else if (part == 7) p.x += 0.12 * (p.z - hip * 0.2) * sin(t * (own.z > 0.05 ? 9.0 : 1.7)) * (hip < 0.2 && own.y < 1.5 ? 0.4 : 1.0);
	if (own.y > 0.5 && own.y < 1.5) p.y += 0.012 * sin(t * 1.9);
	if (own.y < 0.5) p.y += 0.02 * hip * abs(sin(own.x)) * own.z;
	return p;
}
