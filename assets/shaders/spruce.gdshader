shader_type spatial;
render_mode diffuse_lambert_wrap, cull_disabled;
#include "res://assets/shaders/noise.gdshaderinc"

uniform float snow = 1.0;
uniform sampler2D needle_texture : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 needle_mean : source_color = vec3(0.281, 0.384, 0.221);
varying vec3 world_pos;
varying float upward;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	upward = abs(normalize(MODEL_NORMAL_MATRIX * NORMAL).y);
}

void fragment() {
	vec3 green = OUTPUT_IS_SRGB ? COLOR.rgb : apollo_to_linear(COLOR.rgb);
	vec2 needle_uv = world_pos.xz + world_pos.y * vec2(0.47, 0.83);
	vec3 needles = texture(needle_texture, needle_uv * 3.25).rgb;
	const vec3 LUMA = vec3(0.2126, 0.7152, 0.0722);
	float tone = clamp(dot(needles, LUMA) / max(dot(needle_mean, LUMA), 0.01), 0.47, 1.45);
	float shade = (0.55 + UV.y * 0.25 + UV.x * 0.54) * mix(1.0, tone, 0.73);
	vec2 p = needle_uv;
	float clumps = apollo_noise(p * 5.0) * 0.62 + apollo_noise(p * 14.0) * 0.38;
	float frost = smoothstep(0.49, 0.75, clumps * 0.79 + upward * 0.21) * snow;
	frost *= smoothstep(0.36, 0.91, UV.y) * 0.55 + 0.45;
	vec3 icy = vec3(0.81, 0.87, 0.89);
	if (!OUTPUT_IS_SRGB) {
		icy = apollo_to_linear(icy);
	}
	ALBEDO = mix(green * shade, icy * (0.63 + 0.37 * UV.y) * mix(1.0, tone, 0.17), frost);
	EMISSION = ALBEDO * (OUTPUT_IS_SRGB ? 0.10 : 0.025);
	BACKLIGHT = green * 0.2 * (1.0 - frost);
	ROUGHNESS = mix(0.72, 0.94, frost);
	SPECULAR = 0.24;
}
