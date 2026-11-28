shader_type spatial;
// Laterizi a vista: corsi da 7,5 cm, fughe chiare e colore cotto poco saturo.
#include "res://assets/shaders/noise.gdshaderinc"
uniform vec3 brick_color : source_color = vec3(0.64, 0.40, 0.28);
varying vec3 world_pos;
varying vec3 world_normal;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec2 tangent = normalize(vec2(world_normal.z, -world_normal.x));
	vec2 p = vec2(dot(world_pos.xz, tangent), world_pos.y) / vec2(0.25, 0.075);
	p.x += mod(floor(p.y), 2.0) * 0.5;
	vec2 cell = floor(p);
	vec2 edge = min(fract(p), 1.0 - fract(p));
	vec2 aa = max(fwidth(p), vec2(0.015));
	vec2 mask = 1.0 - smoothstep(vec2(0.025, 0.055), vec2(0.025, 0.055) + aa, edge);
	float joint = max(mask.x, mask.y);
	float fade = 1.0 - smoothstep(22.0, 90.0, length(CAMERA_POSITION_WORLD - world_pos));
	float variation = apollo_hash(cell);
	vec3 brick = brick_color * (0.87 + 0.24 * variation);
	brick *= 0.97 + 0.06 * apollo_noise(world_pos.xz * 50.0 + world_pos.y * 41.0);
	vec3 mortar = vec3(0.30, 0.27, 0.22);
	ALBEDO = mix(brick, mortar, joint * 0.65 * fade);
	ROUGHNESS = 0.88;
	SPECULAR = 0.23;
}
