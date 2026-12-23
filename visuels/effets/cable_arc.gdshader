shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, skip_vertex_transform, shadows_disabled;
// Arc électrique au bout d'un câble : une ligne brisée, redessinée à chaque sursaut.
// INSTANCE_CUSTOM : intensité, numéro du sursaut.

// Signal de l'IA : c'est son courant qui fuit.
uniform vec3 arc_color : source_color = vec3(0.91, 0.945, 0.918);
uniform float brightness = 2.4;
uniform float half_height = 0.16;
uniform float thickness = 0.055;
const float SEGMENTS = 6.0;

varying flat vec2 state;

float hash(float n) {
	return fract(sin(n * 91.7 + state.y * 37.3) * 43758.5453);
}

void vertex() {
	state = INSTANCE_CUSTOM.xy;
	vec3 center = (VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0)).xyz;
	vec3 along = mat3(VIEW_MATRIX) * MODEL_MATRIX[0].xyz;
	vec3 side = normalize(cross(along, center)) * half_height;
	VERTEX = center + along * UV.x + side * VERTEX.y * 2.0;
}

void fragment() {
	float place = UV.x * SEGMENTS;
	float index = floor(place);
	// L'arc part du câble (à gauche) et se débat de plus en plus loin.
	float from = (hash(index) - 0.5) * step(0.5, index);
	float to = hash(index + 1.0) - 0.5;
	float line = mix(from, to, fract(place)) * mix(0.6, 1.5, UV.x);
	float gap = abs((UV.y * 2.0 - 1.0) - line);
	float core = 1.0 - smoothstep(thickness, thickness * 2.5, gap);
	float glow = 0.18 * (1.0 - smoothstep(0.0, 0.5, gap));
	ALBEDO = arc_color * brightness;
	ALPHA = (core + glow) * state.x * (1.0 - smoothstep(0.75, 1.0, UV.x));
}
