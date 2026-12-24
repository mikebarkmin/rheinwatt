shader_type spatial;
render_mode unshaded, cull_disabled, world_vertex_coords, shadows_disabled, depth_draw_never, blend_mix;
// Rain, snow flakes or leaves in a box that goes with the camera. VERTEX: a random place in the box, 0 ... 1; UV: the corner; UV2: luck.
uniform int what = 1;                // 1 rain, 2 snow, 3 leaves
uniform vec3 box = vec3(26.0, 13.0, 26.0);
uniform vec3 wind = vec3(1.2, 0.0, 0.5);
uniform vec3 ride = vec3(0.0);       // how the camera moves, m/s: rain slants towards it
global uniform vec3 sun_light;
global uniform float lamps;
varying float dim;
varying flat float luck;
void vertex() {
	luck = UV2.x;
	float t = TIME;
	vec3 fall = wind + vec3(0.0, what == 1 ? -9.5 - 2.0 * luck : what == 2 ? -1.1 - 0.5 * luck : -0.9 - 0.7 * luck, 0.0);
	vec3 p = VERTEX * box + fall * t;
	if (what > 1) p += vec3(sin(t * (0.7 + luck) + luck * 40.0), 0.0, cos(t * (0.6 + UV2.y) + UV2.y * 40.0)) * (what == 2 ? 0.35 : 0.8);
	p = mod(p - CAMERA_POSITION_WORLD, box) - box * 0.5;
	float far = length(p);
	vec3 to = p / max(far, 0.01);
	vec2 c = UV * 2.0 - 1.0;
	if (what == 1) {
		vec3 way = normalize(fall - ride);
		p += way * c.y * 0.22 + normalize(cross(way, to)) * c.x * 0.0045 * (1.0 + far * 0.12);
	} else {
		vec3 x = normalize(cross(vec3(0.0, 1.0, 0.0), to));
		vec3 y = cross(to, x);
		if (what == 2) p += (x * c.x + y * c.y) * (0.012 + 0.012 * UV2.y) * (1.0 + far * 0.05);
		else {
			float a = t * (1.5 + 2.0 * luck) + luck * 9.0;
			float b = t * (1.1 + UV2.y) + UV2.y * 9.0;
			vec3 u = vec3(cos(a), sin(a) * 0.5, sin(a) * 0.86);
			vec3 v = normalize(cross(u, vec3(sin(b), 0.6, cos(b))));
			p += (u * c.x + v * c.y * 0.7) * 0.055;
		}
	}
	dim = smoothstep(0.7, 1.6, far) * (1.0 - smoothstep(box.x * 0.36, box.x * 0.5, far));
	VERTEX = p + CAMERA_POSITION_WORLD;
}
void fragment() {
	vec2 c = UV * 2.0 - 1.0;
	float light = mix(1.0, 0.45, lamps);
	if (what == 1) {
		ALBEDO = vec3(0.80, 0.88, 1.0) * light;
		ALPHA = 0.42 * dim * (1.0 - abs(c.x));
	} else if (what == 2) {
		ALBEDO = vec3(0.97, 0.98, 1.0) * light;
		ALPHA = dim * (1.0 - smoothstep(0.75, 0.95, length(c)));
	} else {
		if (abs(c.y) > 1.0 - c.x * c.x) discard;
		ALBEDO = (luck < 0.4 ? vec3(0.88, 0.58, 0.10) : luck < 0.75 ? vec3(0.82, 0.36, 0.08) : vec3(0.62, 0.18, 0.09)) * sun_light * (abs(c.y) < 0.08 ? 0.7 : 1.0);
		ALPHA = dim;
	}
}
