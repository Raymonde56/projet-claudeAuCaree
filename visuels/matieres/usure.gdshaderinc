// Matières usées, communes à tout le décor. Chaque face porte le numéro de sa matière dans UV.x
// (FactoryMaterials.Id) : un seul matériau habille toutes les machines.
// `control` : 0 = échappe à l'IA (rouille, poussière), 1 = tenu par l'IA (propre, net).

const int MATERIAL_COUNT = 18;
const int CONCRETE = 0;
const int RUBBER = 3;
const int SIGNAL = 7;
const int EMBER = 8;
const int SODIUM = 11;
const int NEW_STEEL = 17;

// Valeurs remplies par FactoryMaterials.
uniform vec3 base_colors[MATERIAL_COUNT] : source_color;
uniform vec3 clean_colors[MATERIAL_COUNT] : source_color;
// Métal, rugosité usée, rugosité propre, part de rouille.
uniform vec4 surfaces[MATERIAL_COUNT];
uniform vec3 rust_color : source_color;
uniform vec3 dust_color : source_color;
// R : grandes taches, G : taches fines, B : distance aux fissures, A : grain.
uniform sampler2D wear_noise : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
// Une valeur par cellule de la zone, avec une cellule de marge.
uniform sampler2D control_map : hint_default_black, filter_linear, repeat_disable;
uniform vec2 zone_size = vec2(1.0);

const float LARGE_SCALE = 0.31;
const float FINE_SCALE = 0.87;
const float CRACK_SCALE = 0.22;

struct Wear {
	vec3 color;
	float metal;
	float roughness;
	float height;
};

float sample_control(vec2 ground_point) {
	return textureLod(control_map, (ground_point + 1.5) / (zone_size + 2.0), 0.0).r;
}

// Plan de projection : la face la plus proche de l'axe. x reste horizontal et y vertical, pour les coulures.
vec2 project_plane(vec3 point, vec3 normal) {
	vec3 facing = abs(normal);
	if (facing.y > max(facing.x, facing.z)) {
		return point.xz;
	}
	return facing.x > facing.z ? point.zy : point.xy;
}

Wear get_wear(int id, vec3 point, vec3 normal, float control) {
	vec2 uv = project_plane(point, normal);
	// Dérivées prises dans le même plan : pas de couture là où le plan change.
	vec2 along_x = project_plane(dFdx(point), normal);
	vec2 along_y = project_plane(dFdy(point), normal);
	float large = textureGrad(wear_noise, uv * LARGE_SCALE, along_x * LARGE_SCALE, along_y * LARGE_SCALE).r;
	vec4 fine_sample = textureGrad(wear_noise, uv * FINE_SCALE, along_x * FINE_SCALE, along_y * FINE_SCALE);
	float fine = fine_sample.g;
	float grain = fine_sample.a;
	vec2 streak_scale = vec2(1.9, 0.13);
	float streak = textureGrad(wear_noise, uv * streak_scale, along_x * streak_scale, along_y * streak_scale).r;
	float vertical = 1.0 - smoothstep(0.5, 0.8, abs(normal.y));

	vec4 surface = surfaces[id];
	// La propreté gagne par taches : on voit l'IA prendre la matière.
	float clean = smoothstep(large * 0.7, large * 0.7 + 0.3, control);
	float worn = 1.0 - clean;
	vec3 color = mix(base_colors[id], clean_colors[id], clean);
	color *= mix(1.0, 0.74 + 0.52 * large, 0.25 + 0.75 * worn);
	color *= mix(1.0, 0.86 + 0.28 * fine, 0.3 + 0.7 * worn);
	float stain = smoothstep(0.5, 0.8, mix(large, streak, vertical * 0.75)) * worn;
	color *= 1.0 - 0.32 * stain * (1.0 - surface.x);
	float height = fine * 0.35 + grain * 0.12 * worn;

	// La rouille part d'en haut et coule.
	float spread = mix(large * 0.7 + fine * 0.3, streak * 0.6 + large * 0.25 + fine * 0.15, vertical);
	float rust = smoothstep(0.02, 0.09, spread - 1.0 + surface.w) * step(0.01, surface.w) * worn;
	color = mix(color, rust_color * mix(0.42, 1.05, fine) * (0.85 + 0.3 * grain), rust);
	height += rust * 0.5 * fine;

	// Peu de poussière sur un tapis qui roule, sur la dalle et sur une tôle neuve, sinon elle dessine un camouflage.
	float dust = smoothstep(0.55, 0.95, normal.y) * smoothstep(0.35, 0.85, large * 0.6 + fine * 0.4) * worn * (id == RUBBER || id == CONCRETE || id == NEW_STEEL ? 0.22 : 0.6);
	color = mix(color, dust_color * (0.85 + 0.3 * grain), dust);

	Wear result;
	result.color = color;
	result.metal = surface.x * (1.0 - rust) * (1.0 - dust);
	result.roughness = clamp(mix(surface.y, surface.z, clean) + 0.16 * (fine - 0.5) + rust * 0.3 + dust * 0.4, 0.1, 1.0);
	result.height = height;
	return result;
}

// Relief tiré de la hauteur, sans texture de normales. S'efface de loin, où il ne ferait que scintiller.
vec3 bump_normal(vec3 normal, vec3 view_point, float height, float strength) {
	vec3 step_x = dFdx(view_point);
	vec3 step_y = dFdy(view_point);
	vec3 across = cross(step_y, normal);
	vec3 up = cross(normal, step_x);
	float area = dot(step_x, across);
	vec3 slope = sign(area) * (dFdx(height) * across + dFdy(height) * up);
	float fade = 1.0 - smoothstep(0.006, 0.03, length(step_x));
	return normalize(abs(area) * normal - strength * fade * slope);
}
