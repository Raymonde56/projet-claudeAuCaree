shader_type spatial;
// Allée du couloir : dalles fissurées et flaques d'abord, puis un sol poli où les lignes de lumière se reflètent.

#include "../matieres/usure.gdshaderinc"
#include "brume.gdshaderinc"

uniform float wear_scale = 0.5;
uniform vec2 slab_size = vec2(2.4, 2.0);
uniform float joint_width = 0.012;
// Le passage a noirci la dalle ; polie, elle est presque noire et renvoie les lumières.
uniform float worn_light = 0.5;
uniform vec3 polished_color : source_color = vec3(0.17, 0.19, 0.195);
// Part du sol mouillée, puis part du sol polie, de 0 à 1.
uniform float wetness = 0.0;
uniform float polish = 0.0;

instance uniform float control = 0.0;

varying vec3 world_point;

void vertex() {
	world_point = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 point = world_point * wear_scale;
	Wear wear = get_wear(CONCRETE, point, vec3(0.0, 1.0, 0.0), control);
	float large = texture(wear_noise, point.zx * 0.23).r;
	float zones = smoothstep(0.5, 0.68, texture(wear_noise, point.xz * 0.11).r);
	float crack = (1.0 - smoothstep(0.02, 0.09, texture(wear_noise, point.xz * CRACK_SCALE).b)) * zones * (1.0 - control);

	vec2 cell = world_point.xz / slab_size + vec2(0.5, 0.0);
	vec2 to_joint = (0.5 - abs(fract(cell) - 0.5)) * slab_size;
	vec2 blur = fwidth(cell) * slab_size;
	vec2 lines = 1.0 - smoothstep(vec2(joint_width), joint_width + blur, to_joint);
	// De loin, un joint plus fin qu'un pixel s'efface au lieu de scintiller.
	lines *= clamp(3.0 * joint_width / blur, 0.0, 1.0);
	float joint = max(lines.x, lines.y);

	float puddle = smoothstep(0.62, 0.56, large + 0.12 * wear.height + (1.0 - wetness) * 0.5) * wetness;
	vec3 color = wear.color * worn_light * (1.0 - 0.7 * crack) * (1.0 - 0.45 * joint);
	color = mix(color, color * 0.45, puddle);
	color = mix(color, polished_color * (1.0 - 0.5 * joint), polish);
	ALBEDO = color;
	ROUGHNESS = mix(mix(wear.roughness, 0.07, puddle), 0.09 + 0.05 * large, polish);
	float relief = wear.height * (1.0 - puddle) * (1.0 - polish) - crack * 0.8 - joint * 0.4;
	NORMAL = bump_normal(NORMAL, VERTEX, relief, 0.02);
	float fade = get_mist(world_point.y, -VERTEX.z);
	ALBEDO *= 1.0 - fade;
	EMISSION = mix(EMISSION, mist_color, fade);
	SPECULAR = 0.5 * (1.0 - fade);
	ROUGHNESS = mix(ROUGHNESS, 1.0, fade);
}
