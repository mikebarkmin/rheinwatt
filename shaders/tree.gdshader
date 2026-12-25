shader_type spatial;
render_mode ambient_light_disabled, specular_disabled, cull_disabled;
// Trees, see scripts/flora.gd. UV.x: 0 leaves, 1 wood, 2 twigs, 3 blossom, 4 thin branches, 5 single leaves; UV.y: a number of its own for each cluster or twig.
// COLOR of the instance: rgb tints the leaves, a is the luck of the tree.
uniform vec3 leaf : source_color = vec3(0.3, 0.6, 0.3);
uniform vec3 bark : source_color = vec3(0.4, 0.3, 0.3);
uniform vec3 bark2 : source_color = vec3(0.3, 0.2, 0.2);
uniform vec3 fall_a : source_color = vec3(0.9, 0.6, 0.1);
uniform vec3 fall_b : source_color = vec3(0.8, 0.4, 0.1);
uniform float late = 0.2;        // how many are still green in autumn
uniform float rough = 1.5;       // breaks the edge of the shade into leaf-like dabs
uniform int skin = 0;            // bark: 0 plain, 1 patches (plane tree), 2 white with dark dashes (birch), 3 orange above (pine)
uniform bool evergreen = false;
uniform float petals = 0.0;      // blossom all over in spring
uniform float early = 1.0;       // size of the leaves in spring
uniform float clear = 0.0;       // leaves right in front of the camera dissolve, so the rider stays in view
uniform vec3 shade = vec3(0.42, 0.58, 0.78);
global uniform vec3 sun_light;
global uniform vec3 sun_dim;
global uniform float autumn;     // see scripts/weather.gd
global uniform float snow;
global uniform float wet;
global uniform float bare;
global uniform float spring;
varying vec3 local;
varying flat float part;
varying flat float own;
varying flat float luck;
varying flat vec3 tone;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5); }
float vn(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
void vertex() {
	local = VERTEX;
	part = floor(UV.x + 0.5);
	own = UV.y;
	luck = COLOR.a;
	tone = COLOR.rgb;
	bool leaves = part < 0.5 || part > 4.5;
	bool gone = evergreen ? false : bare > 0.5 ? leaves || part == 3.0 : part == 2.0 || part == 4.0 || part == 3.0 && spring < 0.5;
	if (gone) VERTEX = vec3(0.0, 1.0, 0.0);
	else {
		float h = max(VERTEX.y - 1.5, 0.0);
		VERTEX.xz += vec2(sin(TIME * 1.1 + luck * 40.0 + VERTEX.y * 0.35), cos(TIME * 0.9 + luck * 31.0 + VERTEX.y * 0.3)) * h * 0.007;
		if (leaves && !evergreen) VERTEX -= NORMAL * (1.0 - early) * spring * 0.55;
	}
}
void fragment() {
	float dither = fract(52.9829189 * fract(dot(floor(FRAGCOORD.xy), vec2(0.06711056, 0.00583715)))) * 1.5;
	bool wood = part == 1.0 || part == 2.0 || part == 4.0;
	if (length(VERTEX) < (wood ? min(clear, 2.4) : clear) + dither) discard;
	vec3 n = FRONT_FACING ? NORMAL : -NORMAL;      // as in the model, from both sides
	float up = (INV_VIEW_MATRIX * vec4(n, 0.0)).y;
	vec3 c;
	if (wood) {
		c = bark;
		float fine = fwidth(local.y);
		if (part == 2.0) c = skin == 2 ? vec3(0.23, 0.17, 0.17) : bark2 * 0.85;
		else if (skin == 1) {          // flakes of olive, grey and cream
			float a = vn(vec2(atan(local.x, local.z) * 2.2, local.y * 1.7) + luck * 20.0);
			c = mix(c, bark2, smoothstep(0.52, 0.54, a));
			c = mix(c, bark * vec3(0.72, 0.76, 0.66), 1.0 - smoothstep(0.32, 0.34, a));
		} else if (skin == 2) {
			float a = vn(vec2(atan(local.x, local.z) * 1.3 + 9.0, local.y * 7.0) + luck * 20.0);
			c = mix(c, bark2, smoothstep(0.70, 0.73, a) * (1.0 - smoothstep(0.03, 0.12, fine)));
			c = mix(c, bark2, (1.0 - smoothstep(0.2, 0.7, local.y)) * 0.6);
			c = mix(c, bark2 * 1.6, smoothstep(7.0, 9.5, local.y) * 0.7);
		} else {
			c = mix(c, bark2, smoothstep(0.55, 0.60, vn(vec2(atan(local.x, local.z) * 3.0, local.y * 0.9) + luck * 20.0)));
			if (skin == 3) c = mix(bark2, c * 1.15, smoothstep(2.0, 4.5, local.y));
		}
		c *= 1.0 - 0.22 * wet;
		float white = part == 2.0 ? step(0.45, own) * 0.85 : smoothstep(0.25, 0.40, up + (vn(local.xz * 3.0 + local.y) - 0.5) * 0.3);
		c = mix(c, vec3(0.90, 0.94, 1.0), white * smoothstep(0.0, 0.5, snow) * 0.95);
	} else if (part == 3.0) {
		c = luck < 0.7 ? vec3(0.95, 0.90, 0.80) : vec3(0.80, 0.30, 0.32);
	} else {
		c = leaf * tone * (0.94 + 0.12 * own);
		if (!evergreen) {
			c = mix(c, mix(c, vec3(0.42, 0.66, 0.10), 0.42), spring * step(c.r, c.g));      // blood plums stay red
			vec3 bloom = luck < 0.45 ? vec3(0.92, 0.50, 0.60) : luck < 0.8 ? vec3(0.93, 0.86, 0.86) : vec3(0.85, 0.32, 0.46);
			c = mix(c, bloom * (0.92 + 0.12 * own), petals * spring);
			vec3 gold = mix(fall_a, fall_b, clamp(luck * 1.3 - 0.15 + (own - 0.5) * 0.5, 0.0, 1.0));
			vec3 turning = mix(c * vec3(1.35, 1.0, 0.6), fall_a, 0.35);
			c = mix(c, fract(luck * 7.31) < late ? turning : gold, autumn);
		}
		vec3 j = vec3(vn(local.xy * 3.4 + local.z), vn(local.zy * 3.4 + 7.0), vn(local.xz * 3.4 + 13.0)) - 0.5;
		n = normalize(n + mat3(VIEW_MATRIX) * j * rough);
		c = mix(c, vec3(0.92, 0.95, 1.0), snow * smoothstep(0.38, 0.46, up + (vn(local.xz * 2.0) - 0.5) * 0.4));
		c *= 1.0 - 0.10 * wet;
	}
	NORMAL = n;
	ALBEDO = c;
	ROUGHNESS = 1.0;
}
void light() {
	if (!LIGHT_IS_DIRECTIONAL) {       // as in cel.gdshader
		float a = ATTENUATION * max(dot(NORMAL, LIGHT) * 0.7 + 0.3, 0.0);
		DIFFUSE_LIGHT += LIGHT_COLOR * 0.25 * (smoothstep(0.10, 0.16, a) + 1.1 * smoothstep(0.30, 0.38, a) + 0.4 * a);
	} else {
		float nl = dot(NORMAL, LIGHT);
		float lit = smoothstep(0.105, 0.135, nl) * smoothstep(0.42, 0.58, ATTENUATION);
		DIFFUSE_LIGHT += mix(shade * sun_dim, vec3(1.0, 0.985, 0.94) * sun_light, lit) + vec3(0.30, 0.24, 0.02) * (part < 0.5 || part > 4.5 ? 1.0 : 0.0) * smoothstep(0.70, 0.72, nl) * lit * sun_light * (1.0 - snow);
	}
}
