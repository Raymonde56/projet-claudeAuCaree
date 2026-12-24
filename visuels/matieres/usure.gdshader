shader_type spatial;
// Machines, châssis des convoyeurs et accessoires.

#include "usure.gdshaderinc"

// Vrai pour un bâtiment : l'usure suit l'objet, et l'IA le tient tout entier ou pas du tout.
// Faux pour les pièces répétées (châssis) : l'usure suit le monde et se raccorde d'une cellule à l'autre.
uniform bool whole_object = true;
// Vrai pour un camion : ses taches le suivent, et il se salit ou se nettoie en passant d'une cellule à l'autre.
uniform bool is_vehicle = false;
uniform vec3 signal_color : source_color;
uniform vec3 sodium_color : source_color;
uniform vec3 ember_color : source_color;
uniform float signal_energy = 3.2;
uniform float sodium_energy = 1.3;
uniform float ember_energy = 3.0;

// Lampe de l'IA, vieille lampe et braise : de 0 (éteinte) à 1.
instance uniform float power = 0.0;
instance uniform float old_lamp = 0.0;
instance uniform float heat = 0.0;
// 1 : épave noircie et cabossée.
instance uniform float wreck = 0.0;

const float DENT = 0.05;
const vec3 SOOT = vec3(0.012, 0.011, 0.010);

varying flat int material_id;
varying float control;
varying vec3 wear_point;
varying vec3 wear_normal;

void vertex() {
	material_id = int(floor(UV.x));
	vec3 origin = MODEL_MATRIX[3].xyz;
	if (is_vehicle) {
		wear_point = VERTEX;
		wear_normal = NORMAL;
		control = sample_control(origin.xz);
	} else if (whole_object) {
		// Décalage propre à chaque bâtiment : deux machines voisines n'ont pas les mêmes taches.
		wear_point = VERTEX + vec3(origin.x * 1.37, 0.0, origin.z * 2.11);
		wear_normal = NORMAL;
		// Arrondi à la cellule : une pièce mobile décalée du centre garde l'état de son bâtiment.
		control = sample_control(round(origin.xz));
		// Le bruit dépend de la position : les arêtes dédoublées bougent ensemble, sans trou.
		vec3 bend = sin(VERTEX.yzx * 13.0 + origin.xzx) + sin(VERTEX.zxy * 23.0);
		VERTEX += wreck * DENT * bend * smoothstep(0.08, 0.4, VERTEX.y);
	} else {
		wear_point = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
		wear_normal = normalize(mat3(MODEL_MATRIX) * NORMAL);
		control = sample_control(wear_point.xz);
	}
}

void fragment() {
	Wear wear = get_wear(material_id, wear_point, normalize(wear_normal), control * (1.0 - wreck));
	float soot = wreck * (0.72 + 0.3 * wear.height);
	ALBEDO = mix(wear.color, SOOT, soot);
	METALLIC = wear.metal * (1.0 - soot);
	ROUGHNESS = mix(wear.roughness, 0.95, soot);
	NORMAL = bump_normal(NORMAL, VERTEX, wear.height, 0.010);
	if (material_id == SIGNAL) {
		EMISSION = signal_color * signal_energy * power * control + sodium_color * sodium_energy * old_lamp * (1.0 - control);
	} else if (material_id == EMBER) {
		EMISSION = ember_color * ember_energy * heat * (0.6 + 0.8 * wear.height);
	}
}
