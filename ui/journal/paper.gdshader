shader_type canvas_item;
// Feuille vieillie, avec son ombre. Le rectangle dépasse de la feuille de `margin` pixels de chaque côté.

uniform vec2 rect_size = vec2(700.0, 560.0);
uniform float margin = 48.0;
uniform vec3 paper_color : source_color = vec3(0.73, 0.70, 0.61);
uniform vec3 stain_color : source_color = vec3(0.557, 0.29, 0.165);
uniform vec3 shadow_color : source_color = vec3(0.133, 0.149, 0.165);
// Bord déchiré, en pixels. 0 : bord net.
uniform float tear = 5.0;
uniform float shift = 0.0;
// Illustration collée sur la feuille, à `picture_border` pixels du bord. 0 : pas d'illustration.
uniform float picture_border = 0.0;
uniform sampler2D picture : source_color, filter_linear_mipmap;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;

float get_distance(vec2 point, float roughness) {
	vec2 half_size = rect_size * 0.5 - margin;
	vec2 gap = abs(point - rect_size * 0.5) - half_size + roughness;
	return length(max(gap, 0.0)) + min(max(gap.x, gap.y), 0.0);
}

void fragment() {
	vec2 point = UV * rect_size;
	vec2 place = point / 900.0 + shift;
	float fine = texture(noise, place * 3.1).r;
	float broad = texture(noise, place * 0.7).r;
	float edge = get_distance(point, tear * (fine + broad));
	float sheet = 1.0 - smoothstep(-0.7, 0.7, edge);
	// Jaunie vers les bords, tachée par endroits, un pli au milieu.
	float age = smoothstep(-90.0, 0.0, edge) * 0.32 + smoothstep(0.55, 0.85, broad) * 0.22;
	vec3 color = paper_color * (0.93 + 0.12 * fine);
	color = mix(color, stain_color, age * 0.55);
	float fold = abs(point.y - rect_size.y * 0.5);
	color *= 1.0 - 0.10 * (1.0 - smoothstep(0.0, 2.5, fold)) * step(0.5, tear);
	if (picture_border > 0.0) {
		vec2 picture_size = rect_size - 2.0 * (margin + picture_border);
		float inside = 1.0 - smoothstep(-0.7, 0.7, get_distance(point, picture_border));
		color = mix(color, texture(picture, (point - margin - picture_border) / picture_size).rgb, inside);
	}
	float shadow = 0.6 * (1.0 - smoothstep(-20.0, margin * 0.85, get_distance(point - vec2(0.0, 12.0), 0.0)));
	COLOR = vec4(mix(shadow_color * 0.4, color, sheet), max(sheet, shadow) * COLOR.a);
}
