shader_type canvas_item;
// Destello diagonal que recorre las cartas raras y épicas.
uniform vec4 tone : source_color = vec4(1.0, 1.0, 1.0, 0.35);

void fragment() {
	float sweep = fract(TIME * 0.45) * 3.2 - 0.6;
	float band = smoothstep(0.16, 0.0, abs(UV.x + UV.y * 0.6 - sweep));
	COLOR = vec4(tone.rgb, tone.a * band);
}
