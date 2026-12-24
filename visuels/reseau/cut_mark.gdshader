shader_type spatial;
render_mode unshaded, skip_vertex_transform, depth_test_disabled, cull_disabled, shadows_disabled, fog_disabled;
// Croix posée sur une coupure, face à la caméra. Elle se voit aussi hors de la vue réseau.
// INSTANCE_CUSTOM.z : ouverture de la coupure.

#include "res://visuels/reseau/cable_curve.gdshaderinc"

uniform vec3 cross_color : source_color = vec3(0.816, 0.286, 0.184);
uniform vec3 outline_color : source_color = vec3(0.133, 0.149, 0.165);
uniform float size = 0.3;
// Taille minimale à l'écran, en part de la distance à la caméra.
uniform float min_size = 0.013;

varying vec2 place;

void vertex() {
	vec3 shape = MODEL_MATRIX[1].xyz;
	vec3 middle = MODEL_MATRIX[3].xyz + MODEL_MATRIX[0].xyz * get_cable_progress(shape, 0.5);
	middle.y = max(middle.y, shape.z);
	vec3 center = (VIEW_MATRIX * vec4(middle, 1.0)).xyz;
	// La croix s'abat sur le câble au moment de la coupure.
	float scale = max(size, -center.z * min_size) * smoothstep(0.0, 0.5, INSTANCE_CUSTOM.z) * (2.0 - INSTANCE_CUSTOM.z);
	place = VERTEX.xy;
	VERTEX = center + vec3(VERTEX.xy * scale, 0.0);
}

void fragment() {
	vec2 p = abs(vec2(place.x + place.y, place.x - place.y)) * 0.7071;
	float bars = max(min(0.17 - p.x, 0.8 - p.y), min(0.17 - p.y, 0.8 - p.x));
	float pixel = max(fwidth(place.x), 0.001);
	float inside = clamp(bars / pixel + 0.5, 0.0, 1.0);
	ALBEDO = mix(outline_color, cross_color, inside);
	ALPHA = clamp((bars + 0.12) / pixel + 0.5, 0.0, 1.0);
}
