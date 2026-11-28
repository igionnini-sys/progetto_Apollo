shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, specular_schlick_ggx;
// Coppi piemontesi in terracotta con curvatura 3D sulle normali, sovrapposizione e muschio leggero.
#include "res://assets/shaders/noise.gdshaderinc"

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 c = apollo_to_linear(COLOR.rgb);
	float tile_Mask = step(0.001, length(UV));
	float course = UV.y / 0.40;
	float row = floor(course);
	float row_f = fract(course);
	float column = (UV.x + mod(row, 2.0) * 0.11) / 0.24;
	float col_f = fract(column);

	float wave = cos(col_f * 6.2831853);
	float ridge = 0.5 + 0.5 * wave;
	float valley = 1.0 - ridge;
	float lip = smoothstep(0.74, 0.96, row_f);
	float under_shadow = (1.0 - smoothstep(0.0, 0.18, row_f)) * (0.6 + 0.4 * valley);

	vec2 tile_id = vec2(floor(column), row);
	float tint = apollo_hash(tile_id);
	float warm = apollo_hash(tile_id + vec2(13.7, 5.3));
	float patina = smoothstep(0.62, 0.88, apollo_fbm(world_pos.xz * 0.35));
	float fade = (1.0 - smoothstep(32.0, 125.0, length(VERTEX))) * tile_Mask;

	vec3 tile_color = c * vec3(0.95 + warm * 0.10, 0.97 + (tint - 0.5) * 0.08, 0.92 - warm * 0.06);
	tile_color = mix(tile_color, tile_color * vec3(0.78, 0.84, 0.68), patina * 0.22);
	float shade = 0.80 + ridge * 0.26 - lip * 0.22 - under_shadow * 0.16 + (tint - 0.5) * 0.14;
	c = mix(c * 0.94, tile_color * shade, fade);

	vec3 n = FRONT_FACING ? NORMAL : -NORMAL;
	vec3 side_axis = normalize(cross(n, vec3(0.0, 1.0, 0.001)));
	float slope_nx = -sin(col_f * 6.2831853) * 0.32 * fade;
	float lip_ny = -lip * 0.24 * fade;
	NORMAL = normalize(n + side_axis * slope_nx + vec3(0.0, lip_ny, 0.0));

	ALBEDO = c;
	ROUGHNESS = clamp(0.78 - ridge * 0.08 * fade + patina * 0.10, 0.64, 0.92);
	SPECULAR = 0.32;
}
