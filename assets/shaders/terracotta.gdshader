shader_type spatial;
render_mode diffuse_burley;
#include "res://assets/shaders/noise.gdshaderinc"
#include "res://assets/shaders/winter_snow.gdshaderinc"

uniform bool winter = false;
varying vec3 local_pos;
varying vec3 world_pos;

void vertex() {
	local_pos = VERTEX;
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = vec2(atan(local_pos.z, local_pos.x) * 0.42, local_pos.y);
	vec3 clay = OUTPUT_IS_SRGB ? COLOR.rgb : apollo_to_linear(COLOR.rgb);
	float grain = apollo_noise(p * 91.0);
	float rings = sin(p.y * 295.0 + apollo_noise(p * 34.0) * 1.3);
	float salt = smoothstep(0.57, 0.87, apollo_noise(p * 9.0)) * (1.0 - smoothstep(0.04, 0.27, p.y));
	ALBEDO = clay * (0.86 + 0.20 * grain + rings * 0.033) + salt * clay * 0.24;
	ROUGHNESS = 0.86 + 0.10 * grain;
	if (winter) {
		vec3 n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
		float frost = smoothstep(0.60, 0.94, n.y) * 0.93;
		vec3 powder = apollo_snow_color(world_pos.xz, OUTPUT_IS_SRGB);
		ALBEDO = mix(ALBEDO, powder, frost);
		EMISSION = apollo_snow_ambient(powder, OUTPUT_IS_SRGB) * frost;
	}
}
