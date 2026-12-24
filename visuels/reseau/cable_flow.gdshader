shader_type spatial;
render_mode unshaded, skip_vertex_transform, depth_test_disabled, cull_disabled, shadows_disabled, fog_disabled;
// Vue réseau : état et débit d'un câble, sur un ruban qui fait face à la caméra.
// Chaque état a sa forme (planche de la direction artistique), la couleur ne fait que la confirmer :
// actif = chevrons, ralenti = trait haché et blocs, coupé = trait rompu, isolé = points immobiles.
// INSTANCE_CUSTOM : état, repères allumés sur 4 (débit), ouverture de la coupure,
// rang depuis le noyau (négatif, décalé d'un, quand le courant remonte vers le noyau).

#include "res://visuels/reseau/cable_curve.gdshaderinc"

const int ACTIVE = 0;
const int SLOWED = 1;
const int ISOLATED = 2;
const int CUT = 3;
// Les repères vont par trains de quatre ; le débit dit combien sont allumés.
const float TRAIN = 4.0;

uniform vec3 active_color : source_color = vec3(0.663, 0.851, 0.706);
uniform vec3 slowed_color : source_color = vec3(0.859, 0.569, 0.18);
uniform vec3 isolated_color : source_color = vec3(0.725, 0.741, 0.722);
uniform vec3 cut_color : source_color = vec3(0.816, 0.286, 0.184);
uniform vec3 outline_color : source_color = vec3(0.133, 0.149, 0.165);
uniform float half_width = 0.19;
// Longueur d'un repère, en mètres.
uniform float chevron_length = 0.34;
uniform float block_length = 0.62;
uniform float dot_length = 0.36;
// Le trait s'arrête juste avant les bornes, pour que deux départs voisins restent lisibles.
uniform float end_margin = 0.05;
uniform float end_fade = 0.15;
// Avancées communes à tous les câbles, en repères.
uniform float active_phase = 0.0;
uniform float slowed_phase = 0.0;
// Rang atteint par l'ouverture de la vue : elle se propage depuis le noyau.
uniform float reveal_front = 0.0;

varying vec2 place;
varying float cable_length;
varying flat vec4 cable;

void vertex() {
	vec3 start = MODEL_MATRIX[3].xyz;
	vec3 span = MODEL_MATRIX[0].xyz;
	vec3 shape = MODEL_MATRIX[1].xyz;
	cable = INSTANCE_CUSTOM;
	cable_length = length(span);
	place = vec2(get_cable_progress(shape, VERTEX.x) * cable_length, VERTEX.z);
	vec3 point = get_cable_point(start, span, shape, VERTEX.x, cable.z);
	vec3 tangent = get_cable_tangent(start, span, shape, VERTEX.x, cable.z);
	vec3 side = normalize(cross(tangent, CAMERA_POSITION_WORLD - point));
	VERTEX = (VIEW_MATRIX * vec4(point + side * VERTEX.z * half_width, 1.0)).xyz;
}

// Couverture lissée d'une forme : positive à l'intérieur, en mètres.
float cover(float inside, float pixel) {
	return clamp(inside / pixel + 0.5, 0.0, 1.0);
}

bool is_lit(float slot) {
	return mod(slot, TRAIN) < cable.y - 0.5;
}

// Distance à l'intérieur de la forme, en mètres.
float draw_active(vec2 p) {
	float slant = p.x + abs(p.y) * 0.85;
	float slot = slant / chevron_length - active_phase;
	float line = 0.018 - abs(p.y);
	if (!is_lit(floor(slot))) {
		return line;
	}
	float chevron = 0.036 - abs(fract(slot) - 0.5) * chevron_length * 0.76;
	return max(line, min(chevron, half_width * 0.86 - abs(p.y)));
}

float draw_slowed(vec2 p) {
	float slot = p.x / block_length - slowed_phase;
	float along = abs(fract(slot) - 0.5) * block_length;
	// Les traits remplissent l'intervalle entre deux blocs.
	float dash = min(0.026 - abs(p.y), abs(along - 0.225) * -1.0 + 0.055);
	if (!is_lit(floor(slot))) {
		return max(dash, min(0.026 - abs(p.y), 0.07 - along));
	}
	return max(dash, min(0.105 - along, 0.105 - abs(p.y)));
}

float draw_isolated(vec2 p) {
	float along = (fract(p.x / dot_length) - 0.5) * dot_length;
	return 0.05 - length(vec2(along, p.y));
}

float draw_cut(vec2 p) {
	return 0.034 - abs(p.y);
}

void fragment() {
	vec2 p = vec2(place.x, place.y * half_width);
	int state = int(cable.x + 0.5);
	float shape;
	vec3 color;
	if (state == ACTIVE) {
		shape = draw_active(p);
		color = active_color;
	} else if (state == SLOWED) {
		shape = draw_slowed(p);
		color = slowed_color;
	} else if (state == ISOLATED) {
		shape = draw_isolated(p);
		color = isolated_color;
	} else {
		shape = draw_cut(p);
		color = cut_color;
	}
	float pixel = max(fwidth(place.y) * half_width, 0.0005);
	float inside = cover(shape, pixel);
	float outline = cover(shape + 0.03, pixel) * 0.75;
	// Le flux naît et s'efface en douceur aux deux bouts.
	float ends = smoothstep(0.0, end_fade, min(place.x, cable_length - place.x) - end_margin);
	float progress = abs(cable.w + place.x / cable_length);
	float revealed = smoothstep(0.0, 0.35, reveal_front - progress);
	// Le front de l'ouverture passe comme une onde plus claire.
	float wave = revealed * (1.0 - smoothstep(0.35, 1.1, reveal_front - progress));
	ALBEDO = mix(outline_color, mix(color, vec3(1.0), wave * 0.5), inside);
	ALPHA = max(inside, outline) * revealed * ends;
}
