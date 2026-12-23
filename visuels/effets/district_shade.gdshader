shader_type spatial;
render_mode unshaded, blend_mix, cull_front, depth_test_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// Nuit d'un quartier coupé : un volume retrouve la position de chaque pixel et l'assombrit, sol et bâtiments compris.

uniform sampler2D depth_texture : hint_depth_texture, repeat_disable, filter_nearest;
// Une valeur par parcelle : 0 = éclairée, 1 = éteinte.
uniform sampler2D darkness : repeat_disable, filter_linear;
uniform vec3 shade_color : source_color = vec3(0.05, 0.057, 0.063);
uniform float strength = 0.72;
// Coin et taille du quartier, en mètres.
uniform vec4 area = vec4(0.0, 0.0, 1.0, 1.0);
uniform float edge = 0.25;
// Largeur du fondu entre deux parcelles, en part de parcelle : on doit voir chaque lampe lâcher.
uniform float patch_blur : hint_range(0.05, 1.0) = 0.35;

float read_darkness(vec2 uv) {
	vec2 size = vec2(textureSize(darkness, 0));
	vec2 point = uv * size - 0.5;
	vec2 blend = smoothstep(0.5 - patch_blur * 0.5, 0.5 + patch_blur * 0.5, fract(point));
	return texture(darkness, (floor(point) + blend + 0.5) / size).r;
}

void fragment() {
	float depth = texture(depth_texture, SCREEN_UV).r;
	vec4 view = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth, 1.0);
	vec2 place = (INV_VIEW_MATRIX * vec4(view.xyz / view.w, 1.0)).xz - area.xy;
	vec2 border = min(place, area.zw - place);
	float inside = smoothstep(0.0, edge, min(border.x, border.y));
	ALBEDO = shade_color;
	ALPHA = read_darkness(place / area.zw) * strength * inside;
}
