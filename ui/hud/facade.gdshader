shader_type canvas_item;
// Crépi sale sur les façades et les plaques : taches larges, coulures verticales, grain.

uniform sampler2D wear_noise : filter_linear_mipmap, repeat_enable;
uniform float strength = 0.55;

varying vec2 place;

void vertex() {
	place = VERTEX;
}

void fragment() {
	float large = texture(wear_noise, place * 0.0021).r;
	float streak = texture(wear_noise, place * vec2(0.011, 0.0011)).r;
	float grain = texture(wear_noise, place * 0.006).a;
	COLOR.rgb *= 1.0 + strength * ((large - 0.5) * 0.9 + (streak - 0.5) * 0.9 + (grain - 0.5) * 0.35);
}
