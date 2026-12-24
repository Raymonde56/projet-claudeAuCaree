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
// 1 : le fond d'une carrière, en gravier tassé au lieu de béton.
uniform float slab_gravel[MAX_SLABS];
uniform vec3 gravel_color : source_color = vec3(0.47, 0.44, 0.40);
uniform vec3 dirt_color : source_color = vec3(0.36, 0.31, 0.25);
uniform float dirt_edge = 0.16;
// Distance sur laquelle la campagne s'assombrit, hors de la zone.
uniform float outside_fade = 0.05;

varying vec3 world_point;

void vertex() {
	world_point = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

// x : 1 = terre, 0 = dalle, au bord ébréché. y : 1 = la dalle la plus proche est en gravier.
vec2 get_dirt(vec2 cell, float rough) {
	if (slab_count == 0) {
		return vec2(0.0);
	}
	float outside = 1000.0;
	float gravel = 0.0;
	for (int i = 0; i < slab_count; i++) {
		vec2 away = max(slabs[i].xy - cell, cell - slabs[i].xy - slabs[i].zw);
		float reach = max(away.x, away.y);
		if (reach < outside) {
			outside = reach;
			gravel = slab_gravel[i];
		}
	}
	float soft = mix(0.04, 0.7, gravel);
	return vec2(smoothstep(0.0, soft, outside - dirt_edge * rough + soft * 0.5 * gravel), gravel);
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
	vec2 slab = get_dirt(cell, clods.g);
	float dirt = slab.x;
	float gravel = slab.y * (1.0 - dirt);
	crack *= (1.0 - dirt) * (1.0 - gravel);
	joint *= (1.0 - dirt) * (1.0 - 0.72 * gravel);
	float patches = texture(wear_noise, world_point.xz * 0.053).r;
	vec3 soil = dirt_color * (0.62 + 0.5 * clods.g + 0.35 * patches) * (0.9 + 0.2 * clods.a);

	// Cailloux clairs et ornières plus sombres ; tenu par l'IA, le gravier est ratissé et plus uni.
	vec4 stones = texture(wear_noise, world_point.xz * 1.7);
	float loose = 1.0 - 0.6 * control;
	vec3 grit = gravel_color * (0.8 + loose * (0.55 * (stones.g - 0.5) + 0.35 * (patches - 0.5) + 0.3 * (stones.a - 0.5)) + 0.18 * control);

	ALBEDO = mix(mix(wear.color, grit, gravel), soil, dirt) * (1.0 - 0.72 * crack) * (1.0 - 0.5 * joint) * mix(1.0, outside_light, light_loss);
	ROUGHNESS = mix(wear.roughness, 0.95, max(dirt, gravel));
	NORMAL = bump_normal(NORMAL, VERTEX, wear.height - crack * 0.8 - joint * 0.6 + dirt * clods.g * 0.9 + gravel * stones.g * 0.8, 0.008);
	AO = 1.0 - 0.5 * max(crack, joint);
}
