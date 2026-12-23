shader_type spatial;
// Tapis roulant : des chevrons défilent à la vitesse des items, et s'arrêtent quand la file est bloquée.
// INSTANCE_CUSTOM : décalage, 1 si le tapis roule, virage.

#include "conveyor_path.gdshaderinc"

uniform vec3 belt_color : source_color = vec3(0.27, 0.28, 0.29);
uniform vec3 mark_color : source_color = vec3(0.38, 0.39, 0.4);
// Nombre entier, pour que le motif se raccorde d'une cellule à l'autre.
uniform float marks_per_cell = 2.0;
// Retard des bords sur le centre, en cellules par cellule de largeur.
uniform float mark_slant = 0.64;
uniform float mark_width : hint_range(0.0, 1.0) = 0.24;
uniform float belt_phase = 0.0;

varying flat float phase;
varying flat float turn;
varying vec2 cell_point;

void vertex() {
	phase = INSTANCE_CUSTOM.x + INSTANCE_CUSTOM.y * belt_phase;
	turn = INSTANCE_CUSTOM.z;
	cell_point = VERTEX.xz;
}

void fragment() {
	// Calculé par pixel : des UV posées sur les sommets se casseraient sur la diagonale des tranches du virage.
	vec2 path = locate_on_path(cell_point, turn);
	float along = (path.x + abs(path.y) * mark_slant - phase) * marks_per_cell;
	float distance_to_mark = abs(fract(along) - 0.5);
	float blur = max(fwidth(path.x) * marks_per_cell, 0.001);
	float mark = 1.0 - smoothstep(mark_width * 0.5 - blur, mark_width * 0.5 + blur, distance_to_mark);
	ALBEDO = mix(belt_color, mark_color, mark);
	ROUGHNESS = 0.9;
}
