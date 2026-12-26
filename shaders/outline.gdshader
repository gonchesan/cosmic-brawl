shader_type spatial;
// Contorno por casco invertido, con el mismo grosor en pantalla a cualquier distancia.
render_mode cull_front, unshaded, shadows_disabled;

uniform vec4 ink : source_color = vec4(0.09, 0.06, 0.12, 1.0);
uniform float width = 3.0;
// Para mallas de aristas duras: expande desde el centro y no abre las esquinas.
uniform bool from_center = false;
uniform float sway = 0.0;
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
	vec3 direction = from_center ? normalize(VERTEX + vec3(0.0001)) : NORMAL;
	if (sway > 0.0) {
		vec3 origin = NODE_POSITION_WORLD;
		VERTEX.x += sin(TIME * 1.6 + origin.x * 0.7 + origin.z) * (VERTEX.y + 1.0) * sway;
	}
	vec4 clip = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	vec3 view_normal = normalize(MODELVIEW_NORMAL_MATRIX * direction);
	vec2 offset = (PROJECTION_MATRIX * vec4(view_normal, 0.0)).xy;
	offset = offset / max(length(offset), 0.001);
	clip.xy += offset * width * 2.0 / VIEWPORT_SIZE * clip.w * (VIEWPORT_SIZE.y / 720.0);
	POSITION = clip;
}

void fragment() {
	if (hash(local_position) < dissolve || (ghost > 0.5 && mod(FRAGCOORD.x + FRAGCOORD.y, 8.0) < 2.6)) {
		discard;
	}
	ALBEDO = ink.rgb;
}
