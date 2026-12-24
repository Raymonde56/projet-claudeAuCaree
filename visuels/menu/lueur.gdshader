shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;
// Clarté du dehors au bout du couloir, ou nappe de brume devant : un voile sans bord visible.

uniform vec3 color : source_color;
uniform float energy = 1.0;
uniform float strength = 1.0;

void fragment() {
	vec2 from_center = (UV - 0.5) * 2.0;
	float edge = 1.0 - smoothstep(0.0, 1.0, length(from_center));
	ALBEDO = color * energy;
	ALPHA = edge * strength;
}
