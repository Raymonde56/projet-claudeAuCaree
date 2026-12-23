// Tracé d'un item dans une cellule de convoyeur. Même calcul que conveyor_path.gd.
// Résultat : x, z, cap en radians.
const float HALF_CELL = 0.5;
const float QUARTER_TURN = 1.57079632679;

vec3 sample_cell(float progress, float turn) {
	if (abs(turn) < 0.5) {
		return vec3(progress - HALF_CELL, 0.0, 0.0);
	}
	float angle = progress * QUARTER_TURN;
	return vec3(HALF_CELL * (1.0 - cos(angle)), HALF_CELL * turn * (1.0 - sin(angle)), -turn * (QUARTER_TURN - angle));
}

vec2 rotate_heading(vec2 point, float heading) {
	float c = cos(heading);
	float s = sin(heading);
	return vec2(point.x * c - point.y * s, point.x * s + point.y * c);
}

// Une avancée négative est encore dans la cellule précédente, dont la sortie est notre entrée.
vec3 sample_path(float progress, float turn, float previous_turn) {
	if (progress >= 0.0) {
		return sample_cell(progress, turn);
	}
	vec3 entry = sample_cell(0.0, turn);
	vec3 previous = sample_cell(progress + 1.0, previous_turn);
	vec2 point = entry.xy + rotate_heading(previous.xy - vec2(HALF_CELL, 0.0), entry.z);
	return vec3(point, entry.z + previous.z);
}
