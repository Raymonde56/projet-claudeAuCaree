shader_type canvas_item;
// Trait de lecture : un filet net, un halo court, et des bouts qui s'effacent.

void fragment() {
	float away = abs(UV.y - 0.5) * 2.0;
	float line = 1.0 - smoothstep(0.03, 0.09, away);
	float halo = 0.4 * pow(1.0 - away, 3.0);
	float ends = smoothstep(0.0, 0.09, UV.x) * smoothstep(1.0, 0.91, UV.x);
	COLOR.a *= max(line, halo) * ends;
}
