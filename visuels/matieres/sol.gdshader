shader_type spatial;
// Dalle de béton : joints alignés sur la grille, fissures là où l'IA ne tient pas le terrain.

#include "usure.gdshaderinc"

uniform float joint_width = 0.008;
// Hors de la zone, le sol s'assombrit et n'a plus de joints : on voit où s'arrête l'usine.
uniform float outside_light = 0.42;
// Part de la zone déjà découverte et largeur de sa lisière, en cellules (cinématique d'un nouveau chapitre).
uniform vec2 shown_size = vec2(100000.0);
uniform float shown_edge = 0.0;
// Sites d'une carte à routes (x, y, largeur, hauteur) : ailleurs, de la terre. Zéro dalle : béton partout.
const int MAX_SLABS = 8;
uniform vec4 slabs[MAX_SLABS];
uniform int slab_count = 0;
// 0 : béton. 1 : fond d'une carrière, en gravier tassé. 2 : village, en terre battue et herbe rase.
uniform float slab_ground[MAX_SLABS];
uniform vec3 gravel_color : source_color = vec3(0.47, 0.44, 0.40);
uniform vec3 yard_color : source_color = vec3(0.44, 0.38, 0.30);
uniform vec3 grass_color : source_color = vec3(0.375, 0.365, 0.265);
// Sentiers d'un village : 1 sous les pas, 0 ailleurs. Même cadrage que la zone, sans marge.
uniform sampler2D path_map : hint_default_black, filter_linear, repeat_disable;
uniform vec3 dirt_color : source_color = vec3(0.36, 0.31, 0.25);
uniform float dirt_edge = 0.16;
// Distance sur laquelle la campagne s'assombrit, hors de la zone.
uniform float outside_fade = 0.05;
// Campagne d'une région : l'herbe gagne la terre nue, la roche perce dans les pentes. 0 : terre partout.
uniform float wildness = 0.0;
uniform vec3 meadow_color : source_color = vec3(0.335, 0.350, 0.250);
uniform vec3 cliff_color : source_color = vec3(0.43, 0.415, 0.375);

varying vec3 world_point;
varying float world_up;

void vertex() {
	world_point = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_up = normalize(mat3(MODEL_MATRIX) * NORMAL).y;
}

// x : 1 = terre, 0 = dalle, au bord ébréché. y, z : 1 = la dalle la plus proche est en gravier, est un village.
vec3 get_dirt(vec2 cell, float rough) {
	if (slab_count == 0) {
		return vec3(0.0);
	}
	float outside = 1000.0;
	float ground = 0.0;
	for (int i = 0; i < slab_count; i++) {
		vec2 away = max(slabs[i].xy - cell, cell - slabs[i].xy - slabs[i].zw);
		float reach = max(away.x, away.y);
		if (reach < outside) {
			outside = reach;
			ground = slab_ground[i];
		}
	}
	// Le béton s'arrête net, le reste se fond dans la campagne.
	float loose = min(ground, 1.0);
	float soft = mix(0.04, 0.7, loose);
	return vec3(smoothstep(0.0, soft, outside - dirt_edge * rough + soft * 0.5 * loose), ground == 1.0 ? 1.0 : 0.0, ground == 2.0 ? 1.0 : 0.0);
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

	float light_loss = outside_fade > 0.05 ? smoothstep(0.0, outside_fade, max(outside.x, outside.y)) : 1.0 - inside;
	vec4 clods = texture(wear_noise, world_point.xz * 0.43);
	vec3 slab = get_dirt(cell, clods.g);
	float dirt = slab.x;
	float gravel = slab.y * (1.0 - dirt);
	float yard = slab.z * (1.0 - dirt);
	crack *= (1.0 - dirt) * (1.0 - gravel) * (1.0 - yard);
	joint *= (1.0 - dirt) * (1.0 - 0.72 * gravel) * (1.0 - 0.8 * yard);
	float patches = texture(wear_noise, world_point.xz * 0.053).r;
	vec3 soil = dirt_color * (0.62 + 0.5 * clods.g + 0.35 * patches) * (0.9 + 0.2 * clods.a);

	if (wildness > 0.0) {
		// Deux tailles de taches : des prés vus de haut, des touffes vues de près.
		float wide = texture(wear_noise, world_point.xz * 0.017).r;
		float tuft = texture(wear_noise, world_point.xz * 0.9).g;
		float meadow = smoothstep(0.34, 0.66, wide * 0.55 + patches * 0.35 + (clods.g - 0.5) * 0.45 + (tuft - 0.5) * 0.3);
		soil = mix(soil, meadow_color * (0.55 + 0.5 * tuft + 0.35 * clods.a), meadow * wildness);
		vec4 beds = texture(wear_noise, vec2(world_point.x + world_point.z, world_point.y * 2.6) * 0.13);
		float cliff = smoothstep(0.08, 0.155, 1.0 - world_up + 0.11 * (clods.g - 0.5) + 0.05 * (tuft - 0.5));
		soil = mix(soil, cliff_color * (0.5 + 0.55 * beds.r + 0.3 * (clods.a - 0.5)), cliff * wildness);
	}

	// Cailloux clairs et ornières plus sombres ; tenu par l'IA, le gravier est ratissé et plus uni.
	vec4 stones = texture(wear_noise, world_point.xz * 1.7);
	float loose = 1.0 - 0.6 * control;
	vec3 grit = gravel_color * (0.8 + loose * (0.55 * (stones.g - 0.5) + 0.35 * (patches - 0.5) + 0.3 * (stones.a - 0.5)) + 0.18 * control);

	// L'herbe tient par touffes, sauf sur les sentiers.
	float trodden = texture(path_map, cell / zone_size).r;
	float grass = smoothstep(0.36, 0.62, patches * 0.6 + clods.g * 0.55 - 0.55 * trodden);
	vec3 earth = yard_color * (0.72 + 0.35 * clods.g + 0.2 * stones.a + 0.28 * trodden);
	earth = mix(earth, grass_color * (0.6 + 0.6 * stones.g + 0.25 * clods.a), grass);

	ALBEDO = mix(mix(mix(wear.color, grit, gravel), earth, yard), soil, dirt) * (1.0 - 0.72 * crack) * (1.0 - 0.5 * joint) * mix(1.0, outside_light, light_loss);
	ROUGHNESS = mix(wear.roughness, 0.95, max(dirt, max(gravel, yard)));
	NORMAL = bump_normal(NORMAL, VERTEX, wear.height - crack * 0.8 - joint * 0.6 + dirt * clods.g * 0.9 + gravel * stones.g * 0.8 + yard * (stones.g * grass + clods.g) * 0.8, 0.008);
	AO = 1.0 - 0.5 * max(crack, joint);
}
