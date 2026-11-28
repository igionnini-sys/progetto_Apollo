shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// Asfalto realistico con inerte minerale, rappezzi di bitume, micro-rilievo e fessure.
#include "res://assets/shaders/noise.gdshaderinc"

uniform vec3 base_color : source_color = vec3(0.36, 0.39, 0.42);
uniform float wear = 0.0;

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = world_pos.xz;
	float dist = length(CAMERA_POSITION_WORLD - world_pos);
	float close_detail = 1.0 - smoothstep(10.0, 42.0, dist);
	float mid_detail = 1.0 - smoothstep(22.0, 85.0, dist);

	float patches = apollo_fbm(p * 0.075);
	float repair = smoothstep(0.58, 0.66, apollo_fbm(p * 0.22 + vec2(4.7, 9.1)));
	float coarse = apollo_noise(p * 8.5);
	float fine = apollo_noise(p * 24.0);
	float pebble = smoothstep(0.68, 0.92, apollo_hash(floor(p * 32.0)));

	vec3 c = base_color * (0.84 + patches * 0.24);
	c = mix(c, c * vec3(0.82, 0.83, 0.86), repair * 0.45 * mid_detail);
	c *= 1.0 + ((coarse - 0.5) * 0.14 + (fine - 0.5) * 0.10 + pebble * 0.08) * close_detail;

	float fissure = 0.0;
	if (wear > 0.0) {
		float crack_wave = abs(apollo_fbm(p * 0.65) - 0.5);
		fissure = (1.0 - smoothstep(0.003, 0.015, crack_wave)) * smoothstep(0.38, 0.64, apollo_noise(p * 0.13));
		float seal_band = (1.0 - smoothstep(0.012, 0.036, crack_wave)) * fissure;
		c = mix(c, c * 0.62, seal_band * 0.55 * mid_detail * wear);
		c *= 1.0 - fissure * 0.34 * close_detail * wear;
	}

	float gx = (apollo_noise(p * 14.0 + vec2(0.06, 0.0)) - apollo_noise(p * 14.0 - vec2(0.06, 0.0)));
	float gz = (apollo_noise(p * 14.0 + vec2(0.0, 0.06)) - apollo_noise(p * 14.0 - vec2(0.0, 0.06)));
	vec3 world_n = normalize(vec3(gx * 0.16 * close_detail, 1.0, gz * 0.16 * close_detail));
	NORMAL = normalize((VIEW_MATRIX * vec4(world_n, 0.0)).xyz);

	ALBEDO = c;
	ROUGHNESS = clamp(0.84 - patches * 0.12 - repair * 0.09 - fissure * 0.18 * wear + (fine - 0.5) * 0.08 * close_detail, 0.42, 0.95);
	SPECULAR = 0.38 + pebble * 0.14 * close_detail;
}
