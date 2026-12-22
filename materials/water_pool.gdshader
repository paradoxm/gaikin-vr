shader_type spatial;
render_mode blend_mix, depth_draw_never, diffuse_lambert_wrap, specular_schlick_ggx;

uniform vec4 base : source_color = vec4(0.38, 0.74, 1.0, 0.75);
uniform vec4 rim_col : source_color = vec4(0.85, 0.96, 1.0, 1.0);
// 0 = perfect circle (barrel), 1 = blobby puddle
uniform float wobble = 1.0;
uniform float seed = 0.0;

float hash(float x) { return fract(sin(x * 91.7 + seed * 13.1) * 43758.5453); }
float bump(float a) {
	float s = 0.0;
	for (int k = 1; k <= 4; k++) {
		float fk = float(k);
		s += sin(a * (fk + 1.0) + hash(fk) * 6.28) / fk;
	}
	return s;
}

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float d = length(p);
	float edge = 0.86 + wobble * 0.07 * bump(atan(p.y, p.x));
	if (d > edge) discard;
	float rim = smoothstep(edge - 0.12, edge, d);
	float ripple = 0.5 + 0.5 * sin(d * 28.0 - TIME * 3.0);
	ripple *= smoothstep(0.0, 0.3, d) * (1.0 - rim) * 0.25;
	vec2 hl = p - vec2(-0.3, -0.35);
	float shine = smoothstep(0.18, 0.0, length(hl * vec2(1.0, 2.2)));
	ALBEDO = mix(base.rgb, rim_col.rgb, clamp(rim * 0.8 + ripple + shine, 0.0, 1.0));
	ROUGHNESS = 0.05;
	SPECULAR = 0.9;
	ALPHA = clamp(base.a + rim * 0.2 + shine * 0.3, 0.0, 1.0);
}
