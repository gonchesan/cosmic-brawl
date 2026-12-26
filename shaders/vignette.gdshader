shader_type canvas_item;
uniform vec4 edge : source_color = vec4(0.06, 0.04, 0.14, 0.55);
uniform float pulse = 0.0;

void fragment() {
	float distance_out = length((UV - 0.5) * vec2(1.15, 1.0));
	float amount = smoothstep(0.42, 0.78, distance_out);
	COLOR = vec4(edge.rgb, edge.a * amount * (1.0 + pulse * 0.35 * sin(TIME * 6.0)));
}
