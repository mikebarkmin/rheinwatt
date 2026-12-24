shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, shadows_disabled;
// Distant ridge that fades into the haze towards its foot (UV.y = 0).
global uniform vec3 haze;
global uniform vec3 sun_light;
uniform vec4 col : source_color = vec4(1.0);
void fragment() { ALBEDO = mix(haze, col.rgb * sun_light, smoothstep(0.05, 0.9, UV.y)); }
