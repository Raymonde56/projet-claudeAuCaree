shader_type spatial;
render_mode unshaded, shadows_disabled;
// Voyant d'un trieur coincé : il bat lentement et ne s'éteint jamais tout à fait.

uniform vec3 lamp_color : source_color;
uniform float energy = 1.35;
uniform float beats_per_second = 0.9;
uniform float low_level : hint_range(0.0, 1.0) = 0.35;

void fragment() {
	float beat = 0.5 + 0.5 * sin(TIME * TAU * beats_per_second);
	ALBEDO = lamp_color * energy * mix(low_level, 1.0, smoothstep(0.0, 1.0, beat));
}
