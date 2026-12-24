shader_type canvas_item;
// Voile des passages : un tunnel. Un fond noir grandit depuis le centre (on plonge), ou le jour se resserre (on recule).

// Distances depuis le centre : 1 au milieu des bords de l'écran.
uniform vec3 shade : source_color;
uniform float core = 0.0;
uniform float hole = 2.0;
uniform float softness = 0.5;

void fragment() {
	vec2 square = pow(UV * 2.0 - 1.0, vec2(2.0));
	// Rectangle aux coins ronds, comme le bout d'un couloir.
	float reach = sqrt(sqrt(dot(square, square)));
	float dark = max(1.0 - smoothstep(core - softness, core, reach), smoothstep(hole, hole + softness, reach));
	COLOR = vec4(shade, dark);
}
