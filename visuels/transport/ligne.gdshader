shader_type spatial;
render_mode unshaded, shadows_disabled;
// Trajet d'une ligne de camion : des chevrons qui glissent dans le sens de la marche.

uniform vec3 color : source_color;
uniform float opacity = 0.75;
// En mètres.
uniform float period = 1.5;
uniform float thickness = 0.1;
uniform float slope = 0.13;
// Chemin déjà fait par les chevrons, moins d'une période. Suit le temps du jeu : ils s'arrêtent en pause.
uniform float shift = 0.0;

void fragment() {
	float along = UV.y + abs(UV.x) * slope - shift;
	float place = mod(along, period);
	float soft = fwidth(UV.y);
	float mark = smoothstep(0.0, soft, place) * (1.0 - smoothstep(thickness, thickness + soft, place));
	ALBEDO = color;
	ALPHA = mark * opacity * (1.0 - smoothstep(0.85, 1.0, abs(UV.x)));
}
