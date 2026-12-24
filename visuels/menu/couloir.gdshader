shader_type spatial;
// Pièces du couloir de l'écran titre. Même usure que l'usine, mais l'emprise de l'IA est donnée pièce par pièce.

#include "../matieres/usure.gdshaderinc"
#include "brume.gdshaderinc"

uniform vec3 signal_color : source_color;
uniform vec3 sodium_color : source_color;
uniform vec3 ember_color : source_color;
uniform float signal_energy = 2.6;
uniform float sodium_energy = 2.2;
uniform float ember_energy = 3.0;
// Le bruit est réglé pour des cellules ; le couloir est en mètres.
uniform float wear_scale = 0.5;

const float DETAIL_SCALE = 2.7;

instance uniform float control = 0.0;
// Lampe de l'IA et vieille lampe, de 0 (éteinte) à 1 ; plus pour une ampoule.
instance uniform float power = 0.0;
instance uniform float old_lamp = 0.0;
instance uniform float heat = 0.0;
// 1 : l'usure suit la pièce (bras, navette). 0 : elle suit le monde et se raccorde d'une travée à l'autre.
instance uniform float is_moving = 0.0;
// Voile d'un bâtiment au bout du couloir ; négatif : la pièce est dans le couloir.
instance uniform float far_veil = -1.0;

varying flat int material_id;
varying float height;
varying vec3 wear_point;
varying vec3 wear_normal;

void vertex() {
	material_id = int(floor(UV.x));
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	height = world.y;
	wear_point = mix(world, VERTEX * length(MODEL_MATRIX[0].xyz), is_moving) * wear_scale;
	wear_normal = normalize(mix(mat3(MODEL_MATRIX) * NORMAL, NORMAL, is_moving));
}

void fragment() {
	vec3 side = normalize(wear_normal);
	// Vue de près, une seule échelle de rouille dessine un camouflage : deux échelles mêlées donnent des bords rongés.
	Wear wear = get_wear(material_id, wear_point, side, control);
	Wear detail = get_wear(material_id, wear_point * DETAIL_SCALE + 3.7, side, control);
	float share = 0.5 * (1.0 - control);
	ALBEDO = mix(wear.color, detail.color, share);
	METALLIC = mix(wear.metal, detail.metal, share);
	ROUGHNESS = mix(wear.roughness, detail.roughness, share);
	NORMAL = bump_normal(NORMAL, VERTEX, mix(wear.height, detail.height, share), 0.02);
	if (material_id == SIGNAL) {
		EMISSION = signal_color * signal_energy * power + sodium_color * sodium_energy * old_lamp;
	} else if (material_id == EMBER) {
		EMISSION = ember_color * ember_energy * heat * (0.6 + 0.8 * wear.height);
	}
	float fade = far_veil < 0.0 ? get_mist(height, -VERTEX.z) : get_far_mist(height, far_veil);
	METALLIC *= 1.0 - fade;
	ALBEDO *= 1.0 - fade;
	EMISSION = mix(EMISSION, mist_color, fade);
	SPECULAR = 0.5 * (1.0 - fade);
}
