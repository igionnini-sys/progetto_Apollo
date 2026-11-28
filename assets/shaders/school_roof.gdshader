shader_type spatial;
// Copertura chiara in lamiera aggraffata, distinta dai coppi degli edifici vicini.
#include "res://assets/shaders/noise.gdshaderinc"
uniform vec2 along = vec2(0.377, -0.926);
varying vec3 world_pos;
void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	float p = dot(world_pos.xz, along) / 0.48;
	float edge = min(fract(p), 1.0 - fract(p));
	float aa = max(fwidth(p), 0.008);
	float seam = 1.0 - smoothstep(0.014, 0.025 + aa, edge);
	float fade = 1.0 - smoothstep(40.0, 130.0, length(CAMERA_POSITION_WORLD - world_pos));
	float panel = apollo_hash(vec2(floor(p), 2.7));
	vec3 metal = vec3(0.58, 0.61, 0.59) * (0.96 + 0.07 * panel);
	ALBEDO = metal * (1.0 - 0.30 * seam * fade);
	ROUGHNESS = 0.45 + seam * 0.12;
	METALLIC = 0.35;
	SPECULAR = 0.55;
}
