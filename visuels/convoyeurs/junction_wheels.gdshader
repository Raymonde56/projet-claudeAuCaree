shader_type spatial;
// Galets orientables d'un répartiteur. Chacun pointe dans le sens de marche de l'item qui passe dessus.
// INSTANCE_CUSTOM : virage de l'item en cours (-1 gauche, 0 avant, 1 droite), virage du précédent,
// front de bascule : avancée dans la cellule jusqu'où les galets suivent déjà l'item en cours.

#include "res://visuels/matieres/usure.gdshaderinc"

const float HALF_CELL = 0.5;
const float QUARTER_TURN = 1.57079632679;
// Longueur sur laquelle les galets pivotent, en cellules.
const float SWING = 0.16;

varying flat int material_id;
varying vec3 local_point;
varying vec3 local_normal;
varying float control;

// Cap et avancée d'un item qui passerait par ce point : x en radians, y de 0 (entrée) à 1 (sortie).
vec2 get_heading(vec2 point, float turn) {
	if (abs(turn) < 0.5) {
		return vec2(0.0, point.x + HALF_CELL);
	}
	vec2 from_center = point - vec2(-HALF_CELL, HALF_CELL * turn);
	float angle = atan(from_center.x, -turn * from_center.y);
	return vec2(turn * angle, angle / QUARTER_TURN);
}

void vertex() {
	material_id = int(floor(UV.x));
	local_point = VERTEX;
	local_normal = NORMAL;
	vec2 current = get_heading(UV2, INSTANCE_CUSTOM.x);
	vec2 last = get_heading(UV2, INSTANCE_CUSTOM.y);
	float heading = mix(last.x, current.x, smoothstep(0.0, SWING, INSTANCE_CUSTOM.z - current.y));
	mat2 swivel = mat2(vec2(cos(heading), sin(heading)), vec2(-sin(heading), cos(heading)));
	VERTEX.xz = swivel * (VERTEX.xz - UV2) + UV2;
	NORMAL.xz = swivel * NORMAL.xz;
	control = sample_control((MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xz);
}

void fragment() {
	Wear wear = get_wear(material_id, local_point, normalize(local_normal), control);
	ALBEDO = wear.color;
	METALLIC = wear.metal;
	ROUGHNESS = wear.roughness;
	NORMAL = bump_normal(NORMAL, VERTEX, wear.height, 0.010);
}
