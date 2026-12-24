// People on foot, one MultiMesh, see scripts/folk.gd. UV: tone, bone. UV2: group, the choices in it that show the part.
// Everything arrives in half floats, so no packed number is larger than 2047.
// Instance colour: top + 32 legwear + 512 child + 1024 stoops | hair + 8 skin + 64 shoe + 256 extra | hairstyle + 16 hat + 128 lower + 1024 woman | bag + 8 prop + 128 flags
// Custom: phase of the step, how far they step out, legs + 4 arms + how far that pose has come (0 ... 0.94), turn of the head
struct Who { int child; int old; int hair; int hat; int lower; int woman; int bag; int prop; int flags; int legs; int arms; float phase; float step; float ease; float look; float wide; };

Who who_is(vec4 c, vec4 own, mat4 stand) {
	ivec4 i = ivec4(c + 0.5);
	Who w;
	w.child = (i.r >> 9) & 1; w.old = (i.r >> 10) & 1;
	w.hair = i.b & 15; w.hat = (i.b >> 4) & 7; w.lower = (i.b >> 7) & 7; w.woman = (i.b >> 10) & 1;
	w.bag = i.a & 7; w.prop = (i.a >> 3) & 15; w.flags = (i.a >> 7) & 15;
	int pose = int(own.z);
	w.legs = pose & 3; w.arms = (pose >> 2) & 15;
	w.ease = min((own.z - float(pose)) / 0.94, 1.0);
	w.wide = length(stand[0].xyz) / max(length(stand[1].xyz), 0.01);
	w.phase = own.x; w.step = own.y; w.look = own.w;
	return w;
}
bool shown(Who w, vec2 part) {
	int g = int(part.x + 0.5), bits = int(part.y + 0.5);
	if (g == 0) return true;
	if (g == 6) return (bits & w.flags) != 0;
	int has = g == 1 ? w.hair : g == 2 ? w.hat : g == 3 ? w.lower : g == 4 ? w.bag : g == 5 ? w.prop : w.woman;
	return ((bits >> has) & 1) == 1;
}
vec2 turned(vec2 q, float a) { float c = cos(a), s = sin(a); return vec2(q.x * c - q.y * s, q.x * s + q.y * c); }

// hair lies flat under a hat
vec3 pressed(Who w, vec2 part, vec3 p) {
	if (w.hat > 0 && part.x > 0.5 && part.x < 1.5 && p.y > 1.66) { p.y = 1.66 + (p.y - 1.66) * 0.5; p.xz *= 0.88; }
	return p;
}

// hip and knee of a leg; side: -1 left, 1 right
vec2 leg_of(Who w, float side) {
	float f = w.phase + (side > 0.0 ? 0.0 : PI);
	if (w.legs == 2) return vec2(1.50, -1.46 + 0.05 * sin(w.phase + side));
	if (w.legs == 3) return side > 0.0 ? vec2(2.02, -1.36) : vec2(1.55, -0.30);
	if (w.legs == 1) return vec2(0.22 + 0.62 * sin(f), -(0.35 + 1.25 * pow(max(cos(f + 0.35), 0.0), 1.3))) * vec2(w.step, w.step);
	float reach = w.old == 1 ? 0.26 : 0.41;
	return vec2(0.05 + reach * sin(f), -(0.07 + 0.88 * pow(max(cos(f + 0.40), 0.0), 1.4) * (w.old == 1 ? 0.6 : 1.0))) * w.step + vec2(0.02, -0.03) * side * (1.0 - w.step);
}
// shoulder forwards, elbow, arm sideways away from the body
vec3 arm_pose(Who w, int arms, float side) {
	float f = w.phase + (side > 0.0 ? PI : 0.0), s = sin(f), t = TIME + w.phase * 3.0;
	bool right = side > 0.0;
	vec3 swing = vec3(0.46 * s * w.step, 0.12 + (0.16 + 0.16 * s) * w.step, 0.05);
	if (arms == 1) return right ? vec3(2.75, 0.35, 0.30 + 0.32 * sin(TIME * 8.5)) : vec3(0.05, 0.25, 0.06);
	if (arms == 2) return right ? vec3(0.42 + 0.14 * sin(t * 1.7), 1.25 + 0.30 * sin(t * 2.6), 0.10) : vec3(0.20, 0.85 + 0.22 * sin(t * 1.3), 0.06);
	if (arms == 3) return vec3(0.52, 0.62, -0.02);
	if (arms == 4 && right) return vec3(0.42, 1.80, -0.05);
	if (arms == 5) return right ? vec3(0.45, 1.65, -0.16) : swing;
	if (arms == 6) return right ? vec3(0.28 + 0.05 * s, 0.30, 0.10) : swing;
	if (arms == 7) return right ? vec3(0.62, 1.02 + 0.55 * smoothstep(0.93, 1.0, sin(t * 0.45)), -0.10) : vec3(0.62, 0.98, -0.12);
	if (arms == 8) return vec3(0.46, 0.92, -0.14);
	if (arms == 9) return vec3(-0.16, 0.50, 0.13);
	if (arms == 10) return vec3(0.42, 1.72, -0.42);
	if (arms == 11 && !right) return vec3(0.07 * s * w.step, 0.08, 0.09);
	if (arms == 12) return vec3(0.75 * s * w.step - 0.10, 1.62, 0.10);
	if (arms == 13) return vec3(-0.55, 0.35, -0.05);
	if (arms == 14 && right) return vec3(0.10, 0.10, 0.24);
	if (arms == 15 && !right) return vec3(0.15, 0.10, 1.15);
	return swing;
}
vec3 arm(Who w, vec3 p, float side) {
	vec3 a = mix(arm_pose(w, w.legs == 1 ? 12 : w.legs >= 2 ? 8 : 0, side), arm_pose(w, w.arms, side), w.ease);
	float x = side * (w.woman == 1 ? 0.172 : 0.200);
	vec2 e = vec2(1.12, 0.012);
	p.yz = e + turned(p.yz - e, a.y * (1.0 - smoothstep(1.08, 1.16, p.y)));
	p.yz = vec2(1.39, 0.0) + turned(p.yz - vec2(1.39, 0.0), a.x);
	p.xy = vec2(x, 1.39) + turned(p.xy - vec2(x, 1.39), side * a.z);
	return p;
}
vec3 upper(Who w, vec3 p, bool head) {          // chest and shoulders turn against the hips; old people stoop, joggers lean
	float yaw = -0.13 * sin(w.phase) * w.step * smoothstep(0.98, 1.35, p.y) * (head ? 0.0 : 1.0) + 0.18 * w.look * smoothstep(1.05, 1.4, p.y) * (head ? 0.0 : 1.0);
	p.xz = turned(p.xz, yaw);
	if (w.old == 1) p.yz = vec2(1.10, 0.0) + turned(p.yz - vec2(1.10, 0.0), -0.34 * smoothstep(1.0, 1.3, p.y));
	float lean = w.legs == 1 ? 0.13 * w.step : w.legs == 3 ? -0.30 : w.legs == 2 ? (w.arms == 7 ? 0.10 : -0.06) : (w.arms == 3 ? 0.12 : 0.03 * w.step);
	p.yz = vec2(0.90, 0.0) + turned(p.yz - vec2(0.90, 0.0), -lean);
	return p;
}
float height_of(Who w) {                        // how much lower the hips are than when standing straight
	if (w.legs == 2) return -0.335;
	if (w.legs == 3) return -0.775;
	if (w.legs == 1) return (0.05 * abs(sin(w.phase)) - 0.045) * w.step;
	return -0.058 * sin(w.phase) * sin(w.phase) * w.step + 0.004 * sin(TIME * 1.6 + w.phase * 5.0) * (1.0 - w.step);
}
vec3 posed(Who w, vec3 p, int bone) {
	vec3 hand = vec3(0.0);
	if (bone == 7) return p;                     // rolls along the ground
	if (bone == 1 || bone == 2) {
		vec2 a = leg_of(w, bone == 1 ? -1.0 : 1.0);
		if (w.legs < 2) { vec2 f = vec2(0.09, 0.02); p.yz = mix(p.yz, f + turned(p.yz - f, clamp(-(a.x + a.y) * 0.8, -0.25, 0.5)), 1.0 - smoothstep(0.085, 0.12, p.y)); }
		vec2 k = vec2(0.47, 0.0);
		p.yz = k + turned(p.yz - k, a.y * (1.0 - smoothstep(0.42, 0.52, p.y)));
		p.yz = vec2(0.88, 0.0) + turned(p.yz - vec2(0.88, 0.0), a.x);
	} else if (bone == 3 || bone == 4) {
		p = upper(w, arm(w, p, bone == 3 ? -1.0 : 1.0), false);
	} else if (bone == 5) {
		p = vec3(0.0, 1.49, 0.0) + (p - vec3(0.0, 1.49, 0.0)) * (w.child == 1 ? 1.32 : 1.08);
		p.xz /= mix(w.wide, 1.0, 0.3);              // stout people have no wider heads
		float nod = (w.arms == 5 ? -0.42 : 0.0) + (w.old == 1 ? 0.30 : 0.0) + 0.03 * sin(w.phase * 2.0) * w.step + (w.arms == 2 ? 0.05 * sin(TIME * 3.1 + w.phase * 9.0) : 0.0) + (w.legs == 1 ? 0.10 : 0.0);
		p.yz = vec2(1.50, 0.0) + turned(p.yz - vec2(1.50, 0.0), nod * smoothstep(1.30, 1.50, p.y));       // long hair hangs
		p.xz = turned(p.xz, w.look);
		p = upper(w, p, true);
	} else if (bone == 8 || bone == 9) {
		float side = bone == 8 ? 1.0 : -1.0;
		hand = upper(w, arm(w, vec3(side * (w.woman == 1 ? 0.206 : 0.234), 0.84, -0.035), side), false);
		p += hand;
	} else if (bone == 6) {
		vec2 l = leg_of(w, -1.0), r = leg_of(w, 1.0);
		if (w.legs >= 2) {
			float low = 1.0 - smoothstep(0.80, 0.94, p.y);
			vec3 q = p;
			q.z *= 0.62;
			q.yz = vec2(0.47, 0.0) + turned(q.yz - vec2(0.47, 0.0), l.y * (1.0 - smoothstep(0.42, 0.52, p.y)));
			q.yz = vec2(0.88, 0.0) + turned(q.yz - vec2(0.88, 0.0), l.x);
			p = mix(p, q, low);
		} else {
			float low = max(0.92 - p.y, 0.0), wide = max(l.x, r.x), back = min(l.x, r.x);
			p.z += low * (p.z < 0.0 ? -max(wide, 0.0) : -min(back, 0.0)) * 0.95 + low * 0.10 * sin(w.phase * 2.0) * w.step;
		}
		if (p.y > 0.95 && w.legs < 2 || w.legs >= 2) p = mix(p, upper(w, p, false), smoothstep(0.90, 1.05, p.y));
	} else p = upper(w, p, false);
	p.y += height_of(w);
	p.x += 0.016 * cos(w.phase) * w.step * (w.legs == 1 ? 0.4 : 1.0);
	return p;
}
