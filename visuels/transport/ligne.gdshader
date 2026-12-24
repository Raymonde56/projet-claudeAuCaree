shader_type spatial;
render_mode unshaded, shadows_disabled;
// Trajet d'une ligne de camion : des chevrons qui glissent dans le sens de la marche.

uniform vec3 color : source_color;
uniform float opacity = 0.75;
// En mètres, et en mètres par seconde.
uniform float period = 1.5;
uniform float thickness = 0.1;
uniform float slope = 0.13;
uniform float speed = 0.9;

void fragment() {
	float along = UV.y + abs(UV.x) * slope - TIME * speed;
	float place = mod(along, period);
	float soft = fwidth(UV.y);
	float mark = smoothstep(0.0, soft, place) * (1.0 - smoothstep(thickness, thickness + soft, place));
	ALBEDO = color;
	ALPHA = mark * opacity * (1.0 - smoothstep(0.85, 1.0, abs(UV.x)));
}
