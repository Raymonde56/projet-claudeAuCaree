shader_type spatial;
// Items sur convoyeurs. Le processeur n'envoie les positions qu'à chaque tick de simulation ;
// le glissement entre deux ticks et les virages sont calculés ici.
// INSTANCE_CUSTOM : avancée dans la cellule, déplacement du dernier tick, virage, virage précédent.

#include "conveyor_path.gdshaderinc"

uniform vec3 item_color : source_color = vec3(0.4);
uniform float item_roughness : hint_range(0.0, 1.0) = 0.85;
uniform float interpolation = 1.0;

void vertex() {
	float progress = INSTANCE_CUSTOM.x - INSTANCE_CUSTOM.y * (1.0 - interpolation);
	vec3 path = sample_path(progress, INSTANCE_CUSTOM.z, INSTANCE_CUSTOM.w);
	VERTEX.xz = rotate_heading(VERTEX.xz, path.z) + path.xy;
	NORMAL.xz = rotate_heading(NORMAL.xz, path.z);
}

void fragment() {
	ALBEDO = item_color;
	ROUGHNESS = item_roughness;
}
