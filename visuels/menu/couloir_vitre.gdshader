shader_type spatial;
render_mode cull_disabled, shadows_disabled, ambient_light_disabled, specular_disabled;
// Carreaux dépolis de la verrière et des murs : ils laissent passer un ciel de brume. Certains sont cassés, d'autres noircis.

#include "brume.gdshaderinc"

uniform vec3 sky_color : source_color;
uniform vec3 glass_color : source_color;
uniform sampler2D wear_noise : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float daylight = 1.0;
// Part des carreaux cassés ; crasse sur les autres.
uniform float broken = 0.0;
uniform float dirt = 0.0;
// Ce qu'on voit par un trou : le ciel, déjà pris dans le brouillard.
uniform vec3 hole_color : source_color;

const float ROOF_HEIGHT = 8.55;
const float WALL_PANE = 1.2875;
const float WALL_BASE = 3.3;
const float ROOF_PANE = 1.6;

varying vec3 world_point;

void vertex() {
	world_point = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float hash(vec3 id) {
	return fract(sin(dot(id, vec3(12.9898, 78.233, 37.719))) * 43758.5453);
}

void fragment() {
	float fade = get_mist(world_point.y, -VERTEX.z);
	bool is_hole = false;
	bool is_roof = world_point.y > ROOF_HEIGHT;
	float side = sign(world_point.x);
	// Les montants sont au milieu de chaque mètre.
	vec2 at = vec2(world_point.z + 0.5, is_roof ? abs(world_point.x) / ROOF_PANE : (world_point.y - WALL_BASE) / WALL_PANE);
	// Le numéro reste petit : loin du départ, un hachage de grands nombres ferait des motifs.
	vec3 id = vec3(mod(floor(at.x), 400.0), floor(at.y) + (is_roof ? 10.0 : 0.0), side);
	float chance = hash(id);
	vec4 noise = texture(wear_noise, vec2(world_point.z, is_roof ? world_point.x : world_point.y) * 0.21 + chance);
	if (chance < broken) {
		// Il reste des éclats le long des montants.
		vec2 local = fract(at);
		vec2 edge = min(local, 1.0 - local);
		if (min(edge.x, edge.y) > 0.04 + 0.22 * noise.r * noise.g) {
			// Dans la brume, un vrai trou resterait une tache sombre.
			if (fade <= 0.0) {
				discard;
			}
			is_hole = true;
		}
	}
	float grime = dirt * smoothstep(0.25, 0.8, noise.r * 0.65 + hash(id + 3.0) * 0.45);
	vec3 light = mix(sky_color, glass_color, 0.35) * (0.86 + 0.14 * hash(id + 7.0));
	ALBEDO = vec3(0.0);
	EMISSION = light * daylight * (1.0 - 0.82 * grime);
	if (is_hole) {
		EMISSION = hole_color;
	}
	EMISSION = mix(EMISSION, mist_color, fade);
	ROUGHNESS = 1.0;
}
