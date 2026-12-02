shader_type spatial;
render_mode diffuse_burley;
// Corteccia: solchi verticali, nodi e un po' di muschio sul lato in ombra. Colore per istanza.
#include "res://assets/shaders/noise.gdshaderinc"

varying vec3 local_pos;
varying vec3 world_pos;

void vertex() {
	local_pos = VERTEX;
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 c = apollo_to_linear(COLOR.rgb);
	float angle = atan(local_pos.x, local_pos.z);
	float fissure_n = apollo_noise(vec2(angle * 4.5, world_pos.y * 1.1)) * 0.65 + apollo_noise(vec2(angle * 11.0, world_pos.y * 2.7)) * 0.35;
	float ridge = smoothstep(0.35, 0.7, fissure_n);
	c *= 0.50 + ridge * 0.72;
	float knot = smoothstep(0.82, 0.92, apollo_noise(vec2(angle * 2.0, world_pos.y * 0.9) + 7.0));
	c *= 1.0 - knot * 0.35;
	float moss = smoothstep(0.58, 0.8, apollo_fbm(world_pos.xz * 0.6 + world_pos.y * 0.8)) * (1.0 - smoothstep(0.0, 1.6, world_pos.y) * 0.5);
	c = mix(c, vec3(0.13, 0.19, 0.07), moss * 0.35);
	ALBEDO = c;
	ROUGHNESS = 0.92;
	SPECULAR = 0.12;
	NORMAL = normalize(NORMAL + vec3((fissure_n - 0.5) * 0.6, 0.0, 0.0));
}
