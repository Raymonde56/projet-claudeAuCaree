shader_type spatial;
render_mode skip_vertex_transform;
// Câble en cuivre, visible dans le monde. Le modèle est un tube d'une unité ; la copie donne le départ
// (origine), le vecteur jusqu'à l'arrivée (axe X) et les appuis (axe Y).
// INSTANCE_CUSTOM.z : ouverture de la coupure.

#include "res://visuels/reseau/cable_curve.gdshaderinc"

uniform vec3 copper_color : source_color = vec3(0.69, 0.416, 0.243);
uniform vec3 patina_color : source_color = vec3(0.498, 0.651, 0.631);
uniform float radius = 0.032;
uniform float strand_length = 0.09;

varying vec2 strand;

void vertex() {
	vec3 start = MODEL_MATRIX[3].xyz;
	vec3 span = MODEL_MATRIX[0].xyz;
	vec3 shape = MODEL_MATRIX[1].xyz;
	vec3 tangent = get_cable_tangent(start, span, shape, VERTEX.x, INSTANCE_CUSTOM.z);
	vec3 side = normalize(cross(tangent, vec3(0.0, 1.0, 0.0)));
	vec3 around = side * VERTEX.z + cross(side, tangent) * VERTEX.y;
	vec3 point = get_cable_point(start, span, shape, VERTEX.x, INSTANCE_CUSTOM.z) + around * radius;
	strand = vec2(get_cable_progress(shape, VERTEX.x) * length(span), atan(VERTEX.y, VERTEX.z) / TAU);
	VERTEX = (VIEW_MATRIX * vec4(point, 1.0)).xyz;
	NORMAL = normalize((VIEW_MATRIX * vec4(around, 0.0)).xyz);
}

void fragment() {
	// Brins torsadés, et vert-de-gris par plaques le long du câble.
	float twist = abs(fract(strand.x / strand_length + strand.y * 2.0) - 0.5) * 2.0;
	float patina = smoothstep(0.55, 0.95, sin(strand.x * 2.3) * 0.5 + sin(strand.x * 5.1 + 1.7) * 0.35 + 0.25);
	ALBEDO = mix(copper_color * mix(0.72, 1.15, twist), patina_color * 0.7, patina * 0.45);
	METALLIC = 0.1;
	ROUGHNESS = mix(0.45, 0.85, patina);
}
