shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, skip_vertex_transform, shadows_disabled;
// Étincelle : une traînée fine, blanche de chaleur, qui jaunit puis rougit en refroidissant.

uniform vec3 hot_color : source_color = vec3(1.0, 0.93, 0.8);
uniform vec3 warm_color : source_color = vec3(0.89, 0.608, 0.231);
uniform vec3 cold_color : source_color = vec3(0.557, 0.29, 0.165);
uniform float brightness = 2.2;

varying flat float age;
varying flat float chance;

void vertex() {
	age = INSTANCE_CUSTOM.y;
	chance = INSTANCE_CUSTOM.z;
	float width = INSTANCE_CUSTOM.x * (1.0 - age * 0.6);
	vec3 center = (VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0)).xyz;
	vec3 along = mat3(VIEW_MATRIX) * MODEL_MATRIX[1].xyz;
	// Jamais plus court que large : une étincelle arrêtée reste un point.
	along += normalize(along + vec3(0.0, 0.0001, 0.0)) * width;
	vec3 side = normalize(cross(along, center)) * width;
	VERTEX = center + side * VERTEX.x + along * VERTEX.y;
}

void fragment() {
	vec2 point = UV * 2.0 - 1.0;
	float shape = max(1.0 - point.x * point.x, 0.0) * smoothstep(1.0, 0.0, abs(point.y));
	vec3 color = mix(hot_color, warm_color, smoothstep(0.05, 0.35, age));
	color = mix(color, cold_color, smoothstep(0.45, 0.95, age));
	// Une étincelle mourante scintille.
	float flicker = 1.0 - 0.6 * step(0.5, age) * step(0.5, fract(age * 23.0 + chance * 9.0));
	ALBEDO = color * brightness * flicker;
	ALPHA = shape * (1.0 - smoothstep(0.7, 1.0, age));
}
