shader_type spatial;
// Tapis roulant en caoutchouc : nervures et chevrons défilent à la vitesse des items, et s'arrêtent
// quand la file est bloquée. INSTANCE_CUSTOM : décalage, 1 si le tapis roule, virage.

#include "conveyor_path.gdshaderinc"
#include "res://visuels/matieres/usure.gdshaderinc"

uniform vec3 mark_color : source_color = vec3(0.5, 0.49, 0.45);
// Nombres entiers, pour que le motif se raccorde d'une cellule à l'autre.
uniform float marks_per_cell = 2.0;
uniform float ribs_per_cell = 10.0;
// Retard des bords sur le centre, en cellules par cellule de largeur.
uniform float mark_slant = 0.64;
uniform float mark_width : hint_range(0.0, 1.0) = 0.16;
// Peinture des chevrons, plus effacée là où l'usine est à l'abandon.
uniform float mark_strength : hint_range(0.0, 1.0) = 0.5;
uniform float belt_phase = 0.0;

varying flat float phase;
varying flat float turn;
varying flat int material_id;
varying vec2 cell_point;
varying vec3 world_point;
varying vec3 world_normal;
varying float control;

void vertex() {
	phase = INSTANCE_CUSTOM.x + INSTANCE_CUSTOM.y * belt_phase;
	turn = INSTANCE_CUSTOM.z;
	material_id = int(floor(UV.x));
	cell_point = VERTEX.xz;
	world_point = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = mat3(MODEL_MATRIX) * NORMAL;
	control = sample_control(world_point.xz);
}

void fragment() {
	// Calculé par pixel : des UV posées sur les sommets se casseraient sur la diagonale des tranches du virage.
	vec2 path = locate_on_path(cell_point, turn);
	float pixel = max(fwidth(path.x), 0.0005);
	float along = (path.x + abs(path.y) * mark_slant - phase) * marks_per_cell;
	float distance_to_mark = abs(fract(along) - 0.5);
	float blur = pixel * marks_per_cell;
	float mark = 1.0 - smoothstep(mark_width * 0.5 - blur, mark_width * 0.5 + blur, distance_to_mark);

	float rib_blur = pixel * ribs_per_cell;
	float to_groove = abs(fract((path.x - phase) * ribs_per_cell) - 0.5);
	// De loin, les nervures se fondent dans leur teinte moyenne au lieu de scintiller.
	float groove = mix(smoothstep(0.36 - rib_blur, 0.44 + rib_blur, to_groove), 0.2, smoothstep(0.3, 0.8, rib_blur));

	Wear wear = get_wear(material_id, world_point, normalize(world_normal), control);
	vec3 color = mix(wear.color, mark_color, mark * mark_strength * mix(0.55, 1.0, control));
	ALBEDO = color * (1.0 - 0.5 * groove);
	METALLIC = 0.0;
	ROUGHNESS = wear.roughness;
	NORMAL = bump_normal(NORMAL, VERTEX, wear.height * 0.5 - groove * 0.8, 0.008);
}
