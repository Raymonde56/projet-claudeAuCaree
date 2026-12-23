shader_type spatial;
// Ouvriers, robots, techniciens et saboteurs. Chaque sommet suit un membre (numéro dans UV.y), et un second aux
// articulations (numéro et part dans UV2), dont les poses sont lues dans une texture (PoseAtlas). Le processeur n'écrit que les changements de mouvement.
//
// INSTANCE_CUSTOM : mouvements (précédent * 32 + actuel), heure du changement, phase à cette heure, boucles par seconde.
// COLOR           : phase figée du mouvement précédent, nuance du vêtement, lampe (0 à 1).

const int MATERIAL_COUNT = 17;
const int PART_COUNT = 26;
const int SIGNAL = 7;
const int CLOTH = 12;
const int COVERALL = 14;
const int HOOD = 15;
const float CLIP_BASE = 32.0;

uniform vec3 base_colors[MATERIAL_COUNT] : source_color;
uniform vec4 surfaces[MATERIAL_COUNT];
uniform sampler2D wear_noise : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform vec3 signal_color : source_color;
uniform float signal_energy = 3.2;

uniform sampler2D poses : filter_nearest, repeat_disable;
uniform int frames = 96;
uniform vec3 joints[PART_COUNT];
// Secondes de jeu.
uniform float clock = 0.0;
uniform float blend_seconds = 0.35;

varying flat int material_id;
varying flat vec2 look;
varying vec3 rest_point;
varying float shade;

vec4 mix_turns(vec4 a, vec4 b, float weight) {
	return normalize(mix(a, dot(a, b) < 0.0 ? -b : b, weight));
}

vec3 rotate(vec4 turn, vec3 v) {
	return v + 2.0 * cross(turn.xyz, cross(turn.xyz, v) + turn.w * v);
}

void read_pose(int clip, float phase, int part, out vec4 turn, out vec4 place) {
	float frame = fract(phase) * float(frames);
	int first = int(frame) % frames;
	int second = (first + 1) % frames;
	int row = clip * frames;
	float weight = fract(frame);
	turn = mix_turns(texelFetch(poses, ivec2(part * 2, row + first), 0), texelFetch(poses, ivec2(part * 2, row + second), 0), weight);
	place = mix(texelFetch(poses, ivec2(part * 2 + 1, row + first), 0), texelFetch(poses, ivec2(part * 2 + 1, row + second), 0), weight);
}

// Pose d'un membre à cet instant, fondue avec celle du mouvement précédent.
void get_part(int part, vec4 custom, float old_phase, out vec4 turn, out vec4 place) {
	float age = clock - custom.y;
	read_pose(int(mod(custom.x, CLIP_BASE) + 0.5), custom.z + age * custom.w, part, turn, place);
	float blend = smoothstep(0.0, blend_seconds, age);
	if (blend < 1.0) {
		vec4 old_turn;
		vec4 old_place;
		read_pose(int(custom.x / CLIP_BASE), old_phase, part, old_turn, old_place);
		turn = mix_turns(old_turn, turn, blend);
		place = mix(old_place, place, blend);
	}
}

void vertex() {
	material_id = int(floor(UV.x));
	int part = clamp(int(floor(UV.y)), 0, PART_COUNT - 1);
	rest_point = VERTEX;
	// Creux du vêtement, calculés avec le modèle (humain.py) : 0,5 = pleine lumière.
	shade = min(fract(UV.x) * 2.0, 1.0);
	look = COLOR.yz;
	vec4 turn;
	vec4 place;
	get_part(part, INSTANCE_CUSTOM, COLOR.x, turn, place);
	vec3 point = rotate(turn, (VERTEX - joints[part]) * place.w) + place.xyz;
	vec3 normal = NORMAL;
	if (UV2.y > 0.01) {
		// La peau tourne autour de l'articulation commune au lieu de couper au plus court : un coude plié garde son volume.
		int second = clamp(int(floor(UV2.x)), 0, PART_COUNT - 1);
		vec4 other_turn;
		vec4 other_place;
		get_part(second, INSTANCE_CUSTOM, COLOR.x, other_turn, other_place);
		vec3 hinge = joints[max(part, second)];
		vec3 hinge_here = rotate(turn, hinge - joints[part]) + place.xyz;
		vec3 hinge_there = rotate(other_turn, hinge - joints[second]) + other_place.xyz;
		turn = mix_turns(turn, other_turn, UV2.y);
		point = mix(hinge_here, hinge_there, UV2.y) + rotate(turn, VERTEX - hinge);
	}
	normal = rotate(turn, normal);
	VERTEX = point;
	NORMAL = normal;
}

void fragment() {
	vec4 surface = surfaces[material_id];
	vec3 color = base_colors[material_id];
	// Taches douces, fixées au membre au repos : elles ne glissent pas quand il bouge.
	color *= 0.82 + 0.36 * texture(wear_noise, rest_point.xy * 1.7 + rest_point.z + look.x).r;
	if (material_id == CLOTH || material_id == COVERALL || material_id == HOOD) {
		color *= 0.8 + 0.4 * look.x;
	}
	ALBEDO = color * shade;
	AO = shade;
	METALLIC = surface.x;
	ROUGHNESS = surface.y;
	if (material_id == SIGNAL) {
		EMISSION = signal_color * signal_energy * look.y;
	}
}
