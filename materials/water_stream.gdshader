shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_never, diffuse_lambert_wrap, specular_schlick_ggx;

uniform vec4 base : source_color = vec4(0.35, 0.72, 1.0, 0.72);
uniform vec4 foam : source_color = vec4(0.92, 0.98, 1.0, 1.0);
uniform float speed = 2.0;
uniform float fill = 1.0;
// 1 for a fan sheet: fade towards the outer edge (UV.y = 1)
uniform float edge_fade = 0.0;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), u.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), u.x), u.y);
}

void fragment() {
	if (UV.y > fill) discard;
	float n = noise(vec2(UV.x * 10.0, UV.y * 4.0 - TIME * speed));
	float n2 = noise(vec2(UV.x * 23.0 + 3.0, UV.y * 9.0 - TIME * speed * 1.6));
	float streak = smoothstep(0.62, 0.8, n) + 0.6 * smoothstep(0.7, 0.85, n2);
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	vec3 col = mix(base.rgb, foam.rgb, clamp(streak + fres * 0.6, 0.0, 1.0));
	ALBEDO = col;
	ROUGHNESS = 0.08;
	SPECULAR = 0.8;
	float a = base.a + streak * 0.3 + fres * 0.2;
	a *= 1.0 - edge_fade * smoothstep(0.55, 1.0, UV.y);
	ALPHA = clamp(a, 0.0, 1.0);
}
