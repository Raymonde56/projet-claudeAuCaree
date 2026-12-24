shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// Flamme d'un feu d'habitants, tournée vers la caméra autour de la verticale. Couleur des lampes au sodium.

uniform sampler2D noise : hint_default_white, repeat_enable, filter_linear_mipmap;
uniform vec3 hot_color : source_color = vec3(1.0, 0.86, 0.6);
uniform vec3 flame_color : source_color = vec3(0.89, 0.608, 0.231);
uniform float brightness = 2.4;
instance uniform float strength = 0.0;
instance uniform float shift = 0.0;

void vertex() {
	vec3 center = MODEL_MATRIX[3].xyz;
	vec3 to_camera = CAMERA_POSITION_WORLD - center;
	vec3 side = normalize(vec3(to_camera.z, 0.0, -to_camera.x));
	vec3 place = center + side * VERTEX.x * length(MODEL_MATRIX[0].xyz) + vec3(0.0, VERTEX.y * length(MODEL_MATRIX[1].xyz), 0.0);
	VERTEX = (VIEW_MATRIX * vec4(place, 1.0)).xyz;
	POSITION = PROJECTION_MATRIX * vec4(VERTEX, 1.0);
}

void fragment() {
	float rise = 1.0 - UV.y;
	float wave = texture(noise, vec2(UV.x * 0.22 + shift, UV.y * 0.28 + TIME * 0.42)).r - 0.5;
	float detail = texture(noise, vec2(UV.x * 0.5 - shift, UV.y * 0.55 + TIME * 0.8)).g - 0.5;
	float x = (UV.x - 0.5) * 2.0 + (wave * 1.5 + detail * 0.5) * rise;
	float width = 0.75 * sqrt(rise + 0.03) * (1.0 - rise);
	width = width * 1.7 + 0.02;
	float shape = 1.0 - smoothstep(width * 0.35, width, abs(x));
	shape *= smoothstep(0.0, 0.08, rise) * (1.0 - smoothstep(0.55 + wave * 0.6, 0.95, rise));
	ALBEDO = mix(flame_color, hot_color, shape * (1.0 - rise)) * brightness;
	ALPHA = shape * strength;
}
