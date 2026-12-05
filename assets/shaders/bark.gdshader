shader_type spatial;
render_mode diffuse_burley;
// Corteccia fotografica con rilievo, proiettata lungo il tronco o il ramo.
#include "res://assets/shaders/noise.gdshaderinc"

uniform sampler2D bark_texture : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D bark_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 local_pos;
varying vec3 world_pos;
varying vec2 segment_size;

void vertex() {
	local_pos = VERTEX;
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	segment_size = vec2(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz));
}

void fragment() {
	vec3 base = OUTPUT_IS_SRGB ? COLOR.rgb : apollo_to_linear(COLOR.rgb);
	float wrap = max(1.0, floor(segment_size.x * PI + 0.5));
	vec2 uv = vec2(UV.x * wrap, -local_pos.y * segment_size.y);
	vec3 photo = texture(bark_texture, uv).rgb;
	vec3 mean = vec3(0.449, 0.365, 0.209);
	if (!OUTPUT_IS_SRGB) {
		mean = apollo_to_linear(mean);
	}
	const vec3 LUMA = vec3(0.2126, 0.7152, 0.0722);
	float tone = dot(photo, LUMA) / dot(mean, LUMA);
	vec3 grain = mix(vec3(tone), photo / mean, 0.24);
	float moss = smoothstep(0.54, 0.82, apollo_noise(world_pos.xz * 2.1 + world_pos.y * 1.7));
	ALBEDO = base * mix(vec3(1.0), clamp(grain, vec3(0.27), vec3(1.76)), 0.87);
	ALBEDO *= mix(vec3(1.0), vec3(0.74, 0.95, 0.66), moss * (1.0 - smoothstep(0.0, 2.0, abs(world_pos.y))) * 0.42);
	ROUGHNESS = 0.92;
	SPECULAR = 0.19;
	NORMAL_MAP = texture(bark_normal, uv).rgb;
	NORMAL_MAP_DEPTH = 0.78;
}
