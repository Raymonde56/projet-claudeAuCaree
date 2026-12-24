shader_type spatial;
// Camion et cargaison : l'usure suit l'objet, qui se déplace. L'IA le tient toujours : elle conduit.

#include "res://visuels/matieres/usure.gdshaderinc"

uniform float control : hint_range(0.0, 1.0) = 0.8;
uniform vec3 signal_color : source_color;
uniform float signal_energy = 3.2;
instance uniform float power = 1.0;

varying flat int material_id;
varying vec3 local_point;
varying vec3 local_normal;

void vertex() {
	material_id = int(floor(UV.x));
	local_point = VERTEX;
	local_normal = NORMAL;
}

void fragment() {
	Wear wear = get_wear(material_id, local_point, normalize(local_normal), control);
	ALBEDO = wear.color;
	METALLIC = wear.metal;
	ROUGHNESS = wear.roughness;
	NORMAL = bump_normal(NORMAL, VERTEX, wear.height, 0.010);
	if (material_id == SIGNAL) {
		EMISSION = signal_color * signal_energy * power;
	}
}
