shader_type spatial;
#include "res://assets/shaders/noise.gdshaderinc"
#include "res://assets/shaders/winter_snow.gdshaderinc"

uniform bool winter = false;
varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = world_pos.xz + world_pos.y * vec2(0.53, 0.87);
	float detail = 1.0 - smoothstep(9.0, 42.0, length(VERTEX));
	float grit = apollo_noise(p * 33.0) * detail;
	float aggregate = apollo_noise(p * 11.0) * detail;
	float dirt = smoothstep(0.45, 0.79, apollo_noise(p * 3.6)) * (1.0 - smoothstep(-0.066, -0.015, world_pos.y));
	vec3 stone = apollo_to_linear(COLOR.rgb);
	ALBEDO = stone * (1.0 + (grit - detail * 0.5) * 0.28 + (aggregate - detail * 0.5) * 0.24 - dirt * 0.26);
	ROUGHNESS = 0.91 - dirt * 0.22;
	SPECULAR = 0.28;
	if (winter) {
		vec3 n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
		vec3 powder = apollo_snow_color(world_pos.xz, OUTPUT_IS_SRGB);
		// Il canaletto scuro resta visibile accanto alla calotta sul cordolo.
		float cap = n.y * smoothstep(0.35, 0.73, COLOR.r) * (0.75 + aggregate * 0.20);
		ALBEDO = mix(ALBEDO, powder, cap);
		EMISSION = apollo_snow_ambient(powder, OUTPUT_IS_SRGB) * cap;
	}
}
