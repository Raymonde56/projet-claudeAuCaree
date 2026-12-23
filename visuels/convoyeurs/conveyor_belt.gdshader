shader_type spatial;
// Tapis roulant : des chevrons défilent à la vitesse des items, et s'arrêtent quand la file est bloquée.
// UV.y suit le tracé de 0 (entrée) à 1 (sortie). INSTANCE_CUSTOM : décalage, 1 si le tapis roule.

uniform vec3 belt_color : source_color = vec3(0.27, 0.28, 0.29);
uniform vec3 mark_color : source_color = vec3(0.38, 0.39, 0.4);
// Nombre entier, pour que le motif se raccorde d'une cellule à l'autre.
uniform float marks_per_cell = 2.0;
uniform float mark_slant = 0.45;
uniform float mark_width : hint_range(0.0, 1.0) = 0.24;
uniform float belt_phase = 0.0;

varying flat float phase;

void vertex() {
	phase = INSTANCE_CUSTOM.x + INSTANCE_CUSTOM.y * belt_phase;
}

void fragment() {
	float along = (UV.y + abs(UV.x - 0.5) * mark_slant - phase) * marks_per_cell;
	float distance_to_mark = abs(fract(along) - 0.5);
	float blur = max(fwidth(UV.y) * marks_per_cell, 0.001);
	float mark = 1.0 - smoothstep(mark_width * 0.5 - blur, mark_width * 0.5 + blur, distance_to_mark);
	ALBEDO = mix(belt_color, mark_color, mark);
	ROUGHNESS = 0.9;
}
