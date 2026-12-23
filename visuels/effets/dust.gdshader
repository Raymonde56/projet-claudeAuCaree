shader_type spatial;
render_mode depth_draw_never, cull_disabled, skip_vertex_transform, shadows_disabled, specular_disabled, diffuse_lambert_wrap;
// Bouffée de poussière : elle gonfle vite, s'effiloche, et reçoit la lumière de la scène.
// COLOR : teinte et opacité de départ.

uniform sampler2D depth_texture : hint_depth_texture, repeat_disable, filter_nearest;
uniform float growth = 2.6;
uniform float softness = 0.35;

varying flat float age;
varying flat float chance;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
			mix(hash(cell), hash(cell + vec2(1.0, 0.0)), f.x),
			mix(hash(cell + vec2(0.0, 1.0)), hash(cell + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	age = INSTANCE_CUSTOM.y;
	chance = INSTANCE_CUSTOM.z;
	float size = INSTANCE_CUSTOM.x * mix(1.0, growth, 1.0 - pow(1.0 - age, 3.0));
	float angle = chance * TAU + (chance - 0.5) * age * 1.5;
	vec2 corner = mat2(vec2(cos(angle), sin(angle)), vec2(-sin(angle), cos(angle))) * VERTEX.xy;
	VERTEX = (VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0)).xyz + vec3(corner * size, 0.0);
	NORMAL = normalize(mat3(VIEW_MATRIX) * vec3(0.0, 1.0, 0.0) + vec3(corner, 0.0));
}

void fragment() {
	vec2 point = UV * 2.0 - 1.0;
	vec2 seed = UV * 3.0 + chance * 40.0;
	float cloud = noise(seed + age * 0.6) * 0.65 + noise(seed * 2.3 - age) * 0.35;
	float shape = 1.0 - smoothstep(0.15, 1.0, length(point) + (cloud - 0.5) * 0.7);
	// La matière se troue en vieillissant, au lieu de seulement pâlir.
	shape *= smoothstep(age * 0.65 - 0.25, age * 0.65 + 0.25, cloud + 0.15);
	float depth = texture(depth_texture, SCREEN_UV).r;
	vec4 behind = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth, 1.0);
	float gap = VERTEX.z - behind.z / behind.w;
	ALBEDO = COLOR.rgb * mix(0.8, 1.1, cloud);
	ALPHA = COLOR.a * shape * smoothstep(0.0, 0.08, age) * (1.0 - age * age) * clamp(gap / softness, 0.0, 1.0);
}
