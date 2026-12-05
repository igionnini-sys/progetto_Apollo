shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "res://assets/shaders/noise.gdshaderinc"
#include "res://assets/shaders/winter_snow.gdshaderinc"

// 0 neve soffice, 1 lastricato, 2 strada con carreggiate battute, 3 lamiera.
uniform int surface = 0;
varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = world_pos.xz;
	vec3 n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	float uneven = apollo_noise(p * 0.78) * 0.68 + apollo_noise(p * 3.6 + 5.0) * 0.32;
	float tread = 0.0;
	float snow = 1.0;
	float fine = apollo_noise(p * 23.0);
	vec3 exposed = vec3(0.34, 0.35, 0.36) * (0.82 + fine * 0.29);
	if (surface == 2) {
		float lateral = abs(UV.y);
		float straight = smoothstep(0.4, 4.2, min(UV2.x, UV2.y));
		float ruts = abs(lateral - 0.39 + (uneven - 0.48) * 0.14);
		tread = (1.0 - smoothstep(0.045, 0.17, ruts)) * straight;
		float shoulder = smoothstep(0.51, 0.92, lateral + (uneven - 0.45) * 0.45) * straight;
		snow = mix(0.27 + 0.42 * uneven - tread * (0.35 + fine * 0.13), 1.0, shoulder);
		exposed *= 0.78 + (1.0 - tread) * 0.16;
	} else if (surface == 1) {
		vec2 joints = abs(fract(p / vec2(0.62, 0.41)) - 0.5);
		float pavers = smoothstep(0.468, 0.50, max(joints.x, joints.y));
		snow = 0.73 + 0.27 * smoothstep(0.17, 0.63, uneven) - pavers * (1.0 - uneven) * 0.15;
		exposed = mix(vec3(0.54, 0.52, 0.49), vec3(0.35, 0.34, 0.31), pavers) * (0.91 + fine * 0.16);
	} else if (surface == 3) {
		snow = smoothstep(0.20, 0.63, n.y) * (0.86 + uneven * 0.14);
		exposed = vec3(0.49, 0.52, 0.53) * (0.93 + 0.12 * fine);
	}
	snow = clamp(snow, 0.03, 1.0);
	vec3 powder = apollo_snow_color(p, OUTPUT_IS_SRGB);
	vec3 base = OUTPUT_IS_SRGB ? exposed : apollo_to_linear(exposed);
	ALBEDO = mix(base, powder, snow);
	EMISSION = apollo_snow_ambient(powder, OUTPUT_IS_SRGB) * snow;
	ROUGHNESS = mix(mix(0.64, 0.32, tread), 0.92, snow);
	SPECULAR = mix(0.38, 0.23, snow);
	float footprint = max(length(dFdx(p)), length(dFdy(p)));
	float relief = 1.0 - smoothstep(0.018, 0.10, footprint);
	if (relief > 0.0) {
		vec2 gradient = vec2(apollo_noise(p * 23.0 + vec2(0.35, 0.0)), apollo_noise(p * 23.0 + vec2(0.0, 0.35))) - fine;
		NORMAL = normalize((VIEW_MATRIX * vec4(normalize(n - vec3(gradient.x, 0.0, gradient.y) * relief * snow * 0.18), 0.0)).xyz);
	}
}
