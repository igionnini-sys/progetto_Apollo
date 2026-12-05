shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, specular_schlick_ggx;
// Coppi piemontesi in terracotta: curvatura 3D sulle normali, sovrapposizione, tegole di tono diverso,
// patina e licheni a chiazze, colature scure verso la gronda e qualche tegola sbeccata.
#include "res://assets/shaders/noise.gdshaderinc"
#include "res://assets/shaders/photo.gdshaderinc"
#include "res://assets/shaders/winter_snow.gdshaderinc"

uniform bool winter = false;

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
	// Le file non sono perfettamente allineate: piccolo scarto casuale per ogni fila.
	float column = (UV.x + mod(row, 2.0) * 0.11 + apollo_hash(vec2(row, 1.7)) * 0.03) / 0.24;
	float col_f = fract(column);

	float wave = cos(col_f * 6.2831853);
	float ridge = 0.5 + 0.5 * wave;
	float valley = 1.0 - ridge;
	float lip = smoothstep(0.74, 0.96, row_f);
	float under_shadow = (1.0 - smoothstep(0.0, 0.18, row_f)) * (0.6 + 0.4 * valley);

	vec2 tile_id = vec2(floor(column), row);
	float tint = apollo_hash(tile_id);
	float warm = apollo_hash(tile_id + vec2(13.7, 5.3));
	float rare = apollo_hash(tile_id + vec2(3.3, 29.1));
	float patina = smoothstep(0.62, 0.88, apollo_fbm(world_pos.xz * 0.35));
	float lichen = smoothstep(0.66, 0.86, apollo_fbm(world_pos.xz * 1.7 + 5.0));
	float aged = smoothstep(0.45, 0.8, apollo_fbm(world_pos.xz * 0.12 + 9.0));
	float fade = (1.0 - smoothstep(32.0, 125.0, length(VERTEX))) * tile_Mask;

	vec3 view_normal = FRONT_FACING ? NORMAL : -NORMAL;
	vec3 roof_normal = normalize((INV_VIEW_MATRIX * vec4(view_normal, 0.0)).xyz);
	// Foto della terracotta (solo sul computer).
	ApolloPhoto photo = apollo_photo(world_pos, roof_normal);
	vec3 tile_color = c * photo.tint * vec3(0.95 + warm * 0.10, 0.97 + (tint - 0.5) * 0.08, 0.92 - warm * 0.06);
	// Tegole rifatte: più chiare e rosse; tegole vecchie: più scure e grigie.
	tile_color = mix(tile_color, tile_color * vec3(1.14, 1.04, 0.96), step(0.93, rare) * 0.7);
	tile_color = mix(tile_color, tile_color * vec3(0.78, 0.76, 0.76), aged * 0.45);
	tile_color = mix(tile_color, tile_color * vec3(0.78, 0.84, 0.68), patina * 0.26);
	tile_color = mix(tile_color, vec3(0.30, 0.34, 0.14) * (0.8 + tint * 0.4), lichen * patina * 0.30 * (1.0 - ridge * 0.4));
	float shade = 0.80 + ridge * 0.26 - lip * 0.22 - under_shadow * 0.16 + (tint - 0.5) * 0.14;
	// Sporco che cola dalla tegola di colmo verso la gronda lungo le valli.
	float runoff = smoothstep(0.55, 0.9, apollo_noise(vec2(UV.x * 9.0, UV.y * 0.7))) * valley;
	shade *= 1.0 - runoff * 0.16;
	c = mix(c * 0.94, tile_color * shade, fade);

	// Coperture piane o a terrazzo (senza UV): pianelle quadrate a fila sfalsata, con tono per elemento e sporco.
	if (tile_Mask < 0.5) {
		vec2 g = world_pos.xz / vec2(0.46, 0.28);
		g.x += mod(floor(g.y), 2.0) * 0.5;
		vec2 gc = floor(g);
		vec2 gf = fract(g);
		float flat_fade = 1.0 - smoothstep(25.0, 95.0, length(VERTEX));
		float joint = 1.0 - smoothstep(0.0, 0.08 + fwidth(g.y) * 1.5, min(min(gf.x, 1.0 - gf.x), min(gf.y, 1.0 - gf.y)));
		float element = apollo_hash(gc);
		float soil = apollo_fbm(world_pos.xz * 0.5 + 3.0);
		vec3 flat_color = c * (0.82 + element * 0.28) * (0.86 + soil * 0.22);
		flat_color *= 1.0 - joint * 0.28;
		c = mix(c, flat_color, flat_fade);
	}

	vec3 n = FRONT_FACING ? NORMAL : -NORMAL;
	vec3 side_axis = normalize(cross(n, vec3(0.0, 1.0, 0.001)));
	float slope_nx = -sin(col_f * 6.2831853) * 0.32 * fade;
	float lip_ny = -lip * 0.24 * fade;
	vec3 photo_offset = (VIEW_MATRIX * vec4(photo.normal - roof_normal, 0.0)).xyz;
	NORMAL = normalize(n + side_axis * slope_nx + vec3(0.0, lip_ny, 0.0) + photo_offset);

	ALBEDO = c;
	ROUGHNESS = clamp(0.78 + photo.roughness - ridge * 0.08 * fade + patina * 0.10 + lichen * 0.08, 0.64, 0.94);
	SPECULAR = 0.32;
	if (winter) {
		float drift = apollo_noise(world_pos.xz * 1.3);
		float eave = mix(1.0, smoothstep(0.0, 0.45, UV.y + (drift - 0.52) * 0.5), tile_Mask);
		float snow = smoothstep(0.30, 0.67, roof_normal.y) * mix(0.73, 1.0, eave);
		vec3 powder = apollo_snow_color(world_pos.xz, OUTPUT_IS_SRGB);
		ALBEDO = mix(ALBEDO, powder, snow);
		EMISSION = apollo_snow_ambient(powder, OUTPUT_IS_SRGB) * snow;
		ROUGHNESS = mix(ROUGHNESS, 0.91, snow);
		NORMAL = normalize(mix(NORMAL, view_normal, snow));
	}
}
