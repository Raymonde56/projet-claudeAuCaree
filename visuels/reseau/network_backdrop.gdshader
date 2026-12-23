shader_type spatial;
render_mode unshaded, depth_test_disabled, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// Vue réseau : passe le décor en gris sombre, pour que seuls les câbles gardent une couleur.
// Dessiné avant les autres transparents (render_priority minimale) : il ne recouvre que le décor.

uniform sampler2D screen : hint_screen_texture, filter_nearest;
uniform vec3 shadow_color : source_color = vec3(0.133, 0.149, 0.165);
uniform float brightness = 0.3;
uniform float strength : hint_range(0.0, 1.0) = 0.0;

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

void fragment() {
	vec3 color = textureLod(screen, SCREEN_UV, 0.0).rgb;
	float luminance = dot(color, vec3(0.2126, 0.7152, 0.0722));
	ALBEDO = mix(color, shadow_color * 0.55 + vec3(luminance * brightness), strength);
}
