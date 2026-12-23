shader_type canvas_item;
// Couronne de plaques d'acier, une par bâtiment. La plaque visée s'avance et prend un liseré blanc.

const int MAX_SECTORS = 16;

uniform int sector_count = 10;
// Taille du carré dessiné, en pixels.
uniform float side = 560.0;
uniform float inner_radius = 96.0;
uniform float outer_radius = 218.0;
uniform float hub_radius = 86.0;
uniform float gap = 5.0;
uniform float slide = 9.0;
// Première case de chaque famille : l'espace y est plus large.
uniform float family_starts[MAX_SECTORS];
uniform float lift[MAX_SECTORS];
uniform float locked[MAX_SECTORS];
uniform vec4 plate_color : source_color;
uniform vec4 raised_color : source_color;
uniform vec4 shadow_color : source_color;
uniform vec4 steel_color : source_color;
uniform vec4 signal_color : source_color;
uniform sampler2D wear_noise : filter_linear_mipmap, repeat_enable;

void fragment() {
	vec2 point = (UV - 0.5) * side;
	float radius = length(point);
	float pixel = max(fwidth(radius), 0.0001);
	float sector_step = TAU / float(sector_count);
	float turn = atan(point.y, point.x) + PI * 0.5;
	float place = turn / sector_step;
	int id = int(mod(round(place), float(sector_count)));
	float across = (place - round(place)) * sector_step;
	int next = (id + 1) % sector_count;

	// Distance aux deux bords droits de la case, d'épaisseur constante.
	float half_step = sector_step * 0.5;
	float side_gap = gap * 0.5 + (across > 0.0 ? family_starts[next] : family_starts[id]) * gap * 1.1;
	float to_side = radius * sin(half_step - abs(across)) - side_gap;
	float raised = lift[id];
	float shift = raised * slide;
	float to_rim = outer_radius + shift - radius;
	float inside = min(min(radius - inner_radius - shift * 0.4, to_rim), to_side);
	float cover = smoothstep(-pixel, pixel, inside);

	vec2 seed = vec2(float(id) * 0.37, float(id) * 0.61);
	float large = texture(wear_noise, point * 0.0019 + seed).r;
	float scratch = texture(wear_noise, vec2(turn * 0.35, radius * 0.012)).g;
	float grain = texture(wear_noise, point * 0.007).a;
	vec3 color = mix(plate_color.rgb, raised_color.rgb, raised);
	color *= 1.0 + 0.5 * (large - 0.5) + 0.22 * (scratch - 0.5) + 0.12 * (grain - 0.5);
	// Case verrouillée : tôle hachurée, plus sombre.
	float stripe = abs(fract((point.x + point.y) / 15.0) - 0.5);
	float hatch = smoothstep(0.3 - pixel / 15.0, 0.3 + pixel / 15.0, stripe);
	color = mix(color, color * mix(0.5, 0.8, hatch), locked[id]);
	// Chanfrein : l'arête attrape la lumière.
	color = mix(color, steel_color.rgb, 0.5 * (1.0 - smoothstep(1.0, 1.0 + pixel * 1.5, inside)));
	float edge = 1.0 - smoothstep(4.0 - pixel, 4.0 + pixel, to_rim);
	color = mix(color, signal_color.rgb, edge * raised * (1.0 - 0.6 * locked[id]));

	float to_hub = hub_radius - radius;
	float hub = smoothstep(-pixel, pixel, to_hub);
	vec3 hub_color = shadow_color.rgb * (1.0 + 0.35 * (large - 0.5));
	hub_color = mix(hub_color, steel_color.rgb, 0.7 * (1.0 - smoothstep(1.5, 1.5 + pixel, to_hub)));
	color = mix(color, hub_color, hub);

	float solid = max(cover * 0.97, hub * 0.98);
	// Ombre portée, pour détacher la couronne du décor.
	float shade = 0.5 * (1.0 - smoothstep(outer_radius - 20.0, side * 0.5, radius));
	COLOR = vec4(mix(shadow_color.rgb * 0.4, color, solid), max(solid, shade)) * vec4(1.0, 1.0, 1.0, COLOR.a);
}
