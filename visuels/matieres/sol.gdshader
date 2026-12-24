shader_type spatial;
// Dalle de béton : joints alignés sur la grille, fissures là où l'IA ne tient pas le terrain.

#include "usure.gdshaderinc"

uniform float joint_width = 0.008;
// Hors de la zone, le sol s'assombrit et n'a plus de joints : on voit où s'arrête l'usine.
uniform float outside_light = 0.42;
// Part de la zone déjà découverte et largeur de sa lisière, en cellules (cinématique d'un nouveau chapitre).
uniform vec2 shown_size = vec2(100000.0);
uniform float shown_edge = 0.0;

varying vec3 world_point;

void vertex() {
	world_point = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 cell = world_point.xz + 0.5;
	vec2 outside = max(-cell, cell - min(zone_size, shown_size));
	float inside = 1.0 - smoothstep(-shown_edge, 0.05, max(outside.x, outside.y));
	float control = sample_control(world_point.xz) * inside;
	Wear wear = get_wear(CONCRETE, world_point, vec3(0.0, 1.0, 0.0), control);

	vec4 crack_sample = texture(wear_noise, world_point.xz * CRACK_SCALE);
	float zones = smoothstep(0.52, 0.7, texture(wear_noise, world_point.zx * 0.071).r);
	float crack = (1.0 - smoothstep(0.02, 0.09, crack_sample.b)) * zones * (1.0 - 0.92 * control);

	vec2 to_joint = 0.5 - abs(fract(cell) - 0.5);
	float edge = min(to_joint.x, to_joint.y);
	float blur = max(fwidth(cell.x), fwidth(cell.y));
	float joint = (1.0 - smoothstep(joint_width, joint_width + blur, edge)) * inside;

	ALBEDO = wear.color * (1.0 - 0.72 * crack) * (1.0 - 0.5 * joint) * mix(outside_light, 1.0, inside);
	ROUGHNESS = wear.roughness;
	NORMAL = bump_normal(NORMAL, VERTEX, wear.height - crack * 0.8 - joint * 0.6, 0.008);
	AO = 1.0 - 0.5 * max(crack, joint);
}
