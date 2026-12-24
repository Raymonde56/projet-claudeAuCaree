// Brume au bout du couloir. Le lieu du chapitre reste à distance fixe pendant que l'allée défile : l'allée s'efface donc
// avant lui, sinon il a l'air de glisser sur les dalles.

uniform vec3 mist_color : source_color = vec3(0.0);
// 0 : pas de lieu au bout, l'allée va jusqu'au noir.
uniform float mist = 0.0;

const vec2 LOW_MIST = vec2(9.0, 17.0);
const vec2 HIGH_MIST = vec2(13.0, 24.0);
// Au-dessus de l'allée, la brume se défait : la charpente reste visible au loin.
const vec2 KNEE = vec2(0.3, 2.0);
const vec2 ROOF = vec2(4.5, 8.5);
const vec2 FOOT = vec2(0.75, 1.8);

float get_mist(float height, float away) {
	float low = smoothstep(LOW_MIST.x, LOW_MIST.y, away);
	float high = smoothstep(HIGH_MIST.x, HIGH_MIST.y, away) * (1.0 - smoothstep(ROOF.x, ROOF.y, height));
	return mist * mix(low, high, smoothstep(KNEE.x, KNEE.y, height));
}

// Un bâtiment au bout : ses pieds se perdent, le reste est seulement voilé.
float get_far_mist(float height, float veil) {
	return mist * mix(1.0, veil, smoothstep(FOOT.x, FOOT.y, height));
}
