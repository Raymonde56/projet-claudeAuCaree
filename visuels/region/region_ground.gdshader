shader_type spatial;
// Sol de la maquette de la région. COLOR vient de RegionTerrain :
// r : gravier de la carrière, g : herbe du village, b : bas-côtés des routes.

uniform sampler2D wear_noise : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 soil_color : source_color = vec3(0.36, 0.34, 0.29);
uniform vec3 rock_color : source_color = vec3(0.58, 0.57, 0.53);
uniform vec3 gravel_color : source_color = vec3(0.47, 0.43, 0.38);
uniform vec3 grass_color : source_color = vec3(0.34, 0.38, 0.26);
uniform vec3 verge_color : source_color = vec3(0.40, 0.36, 0.30);

varying vec3 world_point;
varying vec3 world_normal;

void vertex() {
	world_point = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

void fragment() {
	vec4 fine = texture(wear_noise, world_point.xz * 0.11);
	vec4 wide = texture(wear_noise, world_point.xz * 0.019);
	vec4 side = texture(wear_noise, vec2(world_point.x + world_point.z, world_point.y * 2.4) * 0.09);
	float steep = 1.0 - normalize(world_normal).y;
	float rock = smoothstep(0.16, 0.34, steep + 0.16 * (fine.g - 0.5));
	vec4 grain = texture(wear_noise, world_point.xz * 0.47);
	vec3 color = soil_color * (0.5 + 0.35 * fine.g + 0.35 * wide.r + 0.4 * grain.g);
	float tuft = smoothstep(0.45, 0.7, wide.g * 0.55 + fine.r * 0.5);
	color = mix(color, grass_color * (0.45 + 0.5 * fine.g + 0.4 * grain.r), clamp(0.6 * tuft + COLOR.g * (0.65 + 0.35 * tuft), 0.0, 1.0));
	color = mix(color, gravel_color * (0.72 + 0.5 * fine.g), COLOR.r);
	color = mix(color, verge_color * (0.75 + 0.45 * fine.a), COLOR.b * 0.75);
	// Roche en lits, plus sombre vers le bas.
	color = mix(color, rock_color * (0.62 + 0.55 * side.r), rock);

	ALBEDO = color;
	ROUGHNESS = 0.96;
	SPECULAR = 0.2;
}
