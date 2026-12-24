shader_type spatial;
render_mode unshaded;
// The lens of a bicycle lamp: dull by day, lit from the evening on.
global uniform float lamps;
global uniform vec3 sun_light;
uniform vec3 tint : source_color = vec3(1.0);
void fragment() { ALBEDO = mix(tint * 0.5 * sun_light, min(tint * 1.15 + 0.06, vec3(1.0)), smoothstep(0.2, 0.42, lamps)); }
