// Tracé d'un câble, partagé par le cuivre et par le flux qui le recouvre : les deux restent superposés.
// Même calcul que cable_path.gd, à changer ensemble.

// Flèche d'un câble tendu entre deux bornes, en part de sa longueur.
const float SAG_RATIO = 0.045;
const float SAG_MAX = 0.22;
// Un câble coupé s'ouvre au milieu et ses deux bouts retombent, en mètres.
const float CUT_GAP = 0.9;
const float CUT_DROP = 0.38;
const float RAISED_CUT_DROP = 0.06;
// Avancées du modèle posées sur les deux appuis d'un câble qui enjambe un bâtiment.
const float FIRST_SUPPORT = 0.25;
const float LAST_SUPPORT = 0.75;

// Part de la distance parcourue à l'avancée `u` du modèle. `shape` : place des deux appuis, puis leur hauteur.
float get_cable_progress(vec3 shape, float u) {
	if (u < FIRST_SUPPORT) {
		return shape.x * u / FIRST_SUPPORT;
	}
	if (u < LAST_SUPPORT) {
		return mix(shape.x, shape.y, (u - FIRST_SUPPORT) / (LAST_SUPPORT - FIRST_SUPPORT));
	}
	return mix(shape.y, 1.0, (u - LAST_SUPPORT) / (1.0 - LAST_SUPPORT));
}

// Creux d'une portée longue de `len` mètres, à la part `k` de cette portée.
float get_cable_sag(float len, float k) {
	return min(SAG_RATIO * len, SAG_MAX) * 4.0 * k * (1.0 - k);
}

// Point du câble à l'avancée `u` (0 = départ du courant, 1 = arrivée). `cut` : 0 = intact, 1 = rompu.
vec3 get_cable_point(vec3 start, vec3 span, vec3 shape, float u, float cut) {
	float len = length(span);
	float t = get_cable_progress(shape, u);
	vec3 point = start + span * t;
	bool raised = shape.z > 0.0;
	if (!raised) {
		point.y -= get_cable_sag(len, t) * (1.0 - cut);
	} else if (u < FIRST_SUPPORT) {
		float k = u / FIRST_SUPPORT;
		point.y = mix(start.y, shape.z, k) - get_cable_sag(len * shape.x, k);
	} else if (u < LAST_SUPPORT) {
		float k = (u - FIRST_SUPPORT) / (LAST_SUPPORT - FIRST_SUPPORT);
		point.y = shape.z - get_cable_sag(len * (shape.y - shape.x), k) * (1.0 - cut);
	} else {
		float k = (u - LAST_SUPPORT) / (1.0 - LAST_SUPPORT);
		point.y = mix(shape.z, start.y + span.y, k) - get_cable_sag(len * (1.0 - shape.y), k);
	}
	float middle = 1.0 - abs(2.0 * u - 1.0);
	float side = u < 0.5 ? -1.0 : 1.0;
	point += span / len * side * cut * CUT_GAP * 0.5 * middle;
	point.y -= cut * (raised ? RAISED_CUT_DROP : CUT_DROP) * middle * middle * middle;
	return point;
}

vec3 get_cable_tangent(vec3 start, vec3 span, vec3 shape, float u, float cut) {
	// Les deux points restent du même côté de la coupure.
	float from = u < 0.5 ? min(u, 0.489) : u;
	return normalize(get_cable_point(start, span, shape, from + 0.01, cut) - get_cable_point(start, span, shape, from, cut));
}
