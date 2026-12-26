shader_type spatial;
// Dos tonos planos con trama de puntos en el borde de la sombra.
render_mode cull_back, specular_disabled;

uniform vec4 base : source_color = vec4(1.0);
uniform float glow = 0.0;
uniform float dots = 1.0;
uniform float sway = 0.0;
// Mismos índices que en outline.gdshader: ambos pasos comparten la instancia.
instance uniform vec4 flash : source_color, instance_index(0) = vec4(1.0, 1.0, 1.0, 0.0);
instance uniform vec4 tint : source_color, instance_index(1) = vec4(1.0, 1.0, 1.0, 0.0);
instance uniform float dissolve : instance_index(2) = 0.0;
instance uniform float ghost : instance_index(3) = 0.0;

varying vec3 local_position;

float hash(vec3 p) {
	return fract(sin(dot(floor(p * 9.0), vec3(12.99, 78.23, 37.72))) * 43758.55);
}

void vertex() {
	local_position = VERTEX;
	if (sway > 0.0) {
		vec3 origin = NODE_POSITION_WORLD;
		float bend = (VERTEX.y + 1.0) * sway;
		VERTEX.x += sin(TIME * 1.6 + origin.x * 0.7 + origin.z) * bend;
	}
}

void fragment() {
	if (hash(local_position) < dissolve) {
		discard;
	}
	// El rival recordado se ve rayado, como un boceto.
	if (ghost > 0.5 && mod(FRAGCOORD.x + FRAGCOORD.y, 8.0) < 2.6) {
		discard;
	}
	vec3 color = mix(base.rgb, tint.rgb, tint.a);
	ALBEDO = mix(color, flash.rgb, flash.a);
	EMISSION = base.rgb * glow + flash.rgb * flash.a * 0.6;
	ROUGHNESS = 1.0;
}

void light() {
	float facing = dot(NORMAL, LIGHT);
	float lit = smoothstep(0.08, 0.12, facing) * smoothstep(0.35, 0.45, ATTENUATION);
	vec2 cell = mat2(vec2(0.707, 0.707), vec2(-0.707, 0.707)) * FRAGCOORD.xy / 5.0;
	float radius = clamp((facing + 0.35) / 0.45, 0.0, 1.0) * 0.55;
	float dot_mask = step(length(fract(cell) - 0.5), radius) * dots * step(0.4, ATTENUATION);
	DIFFUSE_LIGHT += max(lit, dot_mask * 0.45) * LIGHT_COLOR / PI;
}
