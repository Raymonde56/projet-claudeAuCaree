shader_type spatial;
// Items sur convoyeurs. Le processeur n'envoie les positions qu'à chaque tick de simulation ;
// le glissement entre deux ticks et les virages sont calculés ici.
// INSTANCE_CUSTOM : avancée dans la cellule, déplacement du dernier tick, virage, virage précédent.

#include "conveyor_path.gdshaderinc"
#include "res://visuels/matieres/usure.gdshaderinc"

uniform float interpolation = 1.0;

varying flat int material_id;
varying vec3 local_point;
varying vec3 local_normal;
varying float control;

void vertex() {
	material_id = int(floor(UV.x));
	// L'usure suit l'item, pas le monde : elle ne doit pas glisser quand il avance.
	local_point = VERTEX;
	local_normal = NORMAL;
	float progress = INSTANCE_CUSTOM.x - INSTANCE_CUSTOM.y * (1.0 - interpolation);
	vec3 path = sample_path(progress, INSTANCE_CUSTOM.z, INSTANCE_CUSTOM.w);
	VERTEX.xz = rotate_heading(VERTEX.xz, path.z) + path.xy;
	NORMAL.xz = rotate_heading(NORMAL.xz, path.z);
	control = sample_control((MODEL_MATRIX * vec4(path.x, 0.0, path.y, 1.0)).xz);
}

void fragment() {
	Wear wear = get_wear(material_id, local_point, normalize(local_normal), control);
	ALBEDO = wear.color;
	METALLIC = wear.metal;
	ROUGHNESS = wear.roughness;
	NORMAL = bump_normal(NORMAL, VERTEX, wear.height, 0.010);
}
