shader_type particles;
// Mouvement commun aux étincelles, débris et poussières. Chaque particule est lancée par ParticleLayer.
// CUSTOM : taille, avancement de la vie (0 à 1), hasard, durée de vie en secondes.

uniform float gravity = 9.8;
uniform float drag = 0.0;
// Part de la vitesse gardée après un rebond au sol. Le sol est plat : pas besoin de collision du moteur.
uniform float bounce : hint_range(0.0, 1.0) = 0.35;
uniform float ground_height = 0.03;
// Longueur de la traînée, en secondes de trajet. Zéro : la particule tourne sur elle-même.
uniform float stretch = 0.0;
uniform float spin = 0.0;

mat3 rotate_around(vec3 axis, float angle) {
	float c = cos(angle);
	float s = sin(angle);
	vec3 t = (1.0 - c) * axis;
	return mat3(
			t * axis.x + vec3(c, s * axis.z, -s * axis.y),
			t * axis.y + vec3(-s * axis.z, c, s * axis.x),
			t * axis.z + vec3(s * axis.y, -s * axis.x, c));
}

void process() {
	CUSTOM.y += DELTA / CUSTOM.w;
	if (CUSTOM.y >= 1.0) {
		ACTIVE = false;
	}
	VELOCITY.y -= gravity * DELTA;
	VELOCITY *= exp(-drag * DELTA);
	vec3 place = TRANSFORM[3].xyz + VELOCITY * DELTA;
	if (place.y < ground_height && VELOCITY.y < 0.0) {
		place.y = ground_height;
		VELOCITY *= vec3(bounce * 1.6, -bounce, bounce * 1.6);
	}
	mat3 basis;
	if (stretch > 0.0) {
		// Seul l'axe vertical sert : le shader d'affichage tourne la traînée vers la caméra.
		basis = mat3(vec3(1.0, 0.0, 0.0), VELOCITY * stretch, vec3(0.0, 0.0, 1.0));
	} else {
		vec3 axis = normalize(vec3(CUSTOM.z - 0.5, 0.35, fract(CUSTOM.z * 7.3) - 0.5));
		// La rotation ralentit avec la vie, comme un débris qui se pose.
		float turn = spin * CUSTOM.y * (2.0 - CUSTOM.y);
		float shrink = 1.0 - smoothstep(0.8, 1.0, CUSTOM.y);
		basis = rotate_around(axis, turn + CUSTOM.z * TAU) * (CUSTOM.x * shrink + 0.0001);
	}
	TRANSFORM = mat4(vec4(basis[0], 0.0), vec4(basis[1], 0.0), vec4(basis[2], 0.0), vec4(place, 1.0));
}
