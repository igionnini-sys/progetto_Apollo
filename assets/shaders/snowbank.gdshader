shader_type spatial;
render_mode diffuse_burley;
#include "res://assets/shaders/noise.gdshaderinc"

varying vec3 world_pos;
varying vec3 world_normal;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	vec2 p = world_pos.xz;
	vec3 n = normalize(world_normal);
	float crust = apollo_noise(p * 4.5) * 0.58 + apollo_noise(p * 13.0 + 8.0) * 0.42;
	float footprint = max(fwidth(p.x), fwidth(p.y));
	float fine = 1.0 - smoothstep(0.008, 0.032, footprint);
	float crystals = apollo_noise(p * 47.0);
	float rim = smoothstep(0.48, 0.92, UV.x + (crust - 0.45) * 0.22);
	float dirt = rim * smoothstep(0.19, 0.72, crust);
	vec3 powder = vec3(0.94, 0.96, 0.98);
	vec3 compact = vec3(0.73, 0.78, 0.81);
	vec3 grit = vec3(0.49, 0.46, 0.41);
	if (!OUTPUT_IS_SRGB) {
		powder = apollo_to_linear(powder);
		compact = apollo_to_linear(compact);
		grit = apollo_to_linear(grit);
	}
	vec3 snow = mix(compact, powder, smoothstep(0.19, 0.90, n.y) * (0.78 + crust * 0.22));
	snow = mix(snow, grit, dirt * 0.74);
	ALBEDO = snow * (0.89 + 0.22 * crust + (crystals - 0.5) * 0.28 * fine);
	// La neve resta leggibile con la luce diffusa del cielo anche all'ombra delle facciate.
	EMISSION = ALBEDO * (OUTPUT_IS_SRGB ? vec3(0.17, 0.19, 0.21) : vec3(0.115, 0.13, 0.15));
	ROUGHNESS = mix(0.92, 0.61, rim * (0.50 + 0.50 * crust));
	SPECULAR = 0.22 + 0.10 * rim;
	if (fine > 0.0) {
		vec2 grain = vec2(apollo_noise(p * 47.0 + vec2(0.33, 0.0)), apollo_noise(p * 47.0 + vec2(0.0, 0.33)));
		vec3 relief = vec3(grain.x - crystals, 0.0, grain.y - crystals);
		NORMAL = normalize((VIEW_MATRIX * vec4(normalize(n - relief * 0.36 * fine), 0.0)).xyz);
	}
}
