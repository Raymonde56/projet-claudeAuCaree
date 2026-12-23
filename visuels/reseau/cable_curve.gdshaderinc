// Tracé d'un câble, partagé par le cuivre et par le flux qui le recouvre : les deux restent superposés.

// Flèche d'un câble tendu entre deux bâtiments, en part de sa longueur.
uniform float sag_ratio = 0.045;
uniform float sag_max = 0.22;
// Un câble coupé s'ouvre au milieu et ses deux bouts retombent, en mètres.
uniform float cut_gap = 0.9;
uniform float cut_drop = 0.38;

// Point du câble à l'avancée `t` (0 = départ du courant, 1 = arrivée). `cut` : 0 = intact, 1 = rompu.
vec3 get_cable_point(vec3 start, vec3 span, float t, float cut) {
	float len = length(span);
	vec3 point = start + span * t;
	point.y -= min(sag_ratio * len, sag_max) * 4.0 * t * (1.0 - t) * (1.0 - cut);
	float middle = 1.0 - abs(2.0 * t - 1.0);
	float side = t < 0.5 ? -1.0 : 1.0;
	point += span / len * side * cut * cut_gap * 0.5 * middle;
	point.y -= cut * cut_drop * middle * middle * middle;
	return point;
}

vec3 get_cable_tangent(vec3 start, vec3 span, float t, float cut) {
	// Les deux points restent du même côté de la coupure.
	float from = t < 0.5 ? min(t, 0.489) : t;
	return normalize(get_cable_point(start, span, from + 0.01, cut) - get_cable_point(start, span, from, cut));
}
