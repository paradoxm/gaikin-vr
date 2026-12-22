shader_type spatial;
render_mode unshaded, cull_front;

uniform float width = 0.004;
uniform vec4 color : source_color = vec4(0.16, 0.1, 0.07, 1.0);

void vertex() {
	VERTEX += NORMAL * width;
}

void fragment() {
	ALBEDO = color.rgb;
}
