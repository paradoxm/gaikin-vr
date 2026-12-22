shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never;

uniform vec4 color : source_color = vec4(1.0, 0.8, 0.2, 1.0);

void fragment() {
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	float pulse = 0.55 + 0.45 * sin(TIME * 5.0);
	ALBEDO = color.rgb * (0.2 + rim * 1.2) * pulse;
}
