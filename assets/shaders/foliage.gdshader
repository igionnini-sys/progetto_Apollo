shader_type spatial;
render_mode diffuse_lambert_wrap, cull_disabled;
// Chiome con fogliame fotografico e rametti ritagliati; colori e vento variano per istanza.
#include "res://assets/shaders/noise.gdshaderinc"
#include "res://assets/shaders/winter_snow.gdshaderinc"

uniform float sway = 0.035;
uniform bool grass_blades = false;
uniform bool winter = false;
uniform bool textured_canopy = false;
uniform bool fine_needles = false;
uniform bool hedge_wall = false;
uniform sampler2D canopy_texture : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D branch_texture : source_color, filter_linear_mipmap, repeat_disable;
uniform vec3 canopy_mean : source_color = vec3(0.307, 0.382, 0.166);
uniform vec3 foliage_tint : source_color = vec3(1.0);

varying float local_height;
varying vec3 local_pos;
varying float obj_scale;
varying vec3 crown_dir;
varying float instance_seed;
varying vec3 world_pos;
varying float canopy_height;

void vertex() {
	vec3 origin = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float phase = TIME * 1.3 + origin.x * 0.21 + origin.z * 0.17;
	obj_scale = length(MODEL_MATRIX[0].xyz);
	canopy_height = length(MODEL_MATRIX[1].xyz);
	instance_seed = apollo_hash(origin.xz * 0.37);
	local_pos = VERTEX;
	crown_dir = normalize(MODELVIEW_NORMAL_MATRIX * normalize(VERTEX + vec3(0.0001)));
	// Chioma irregolare: i vertici si spostano lungo la normale con rumore stabile per istanza.
	float big = smoothstep(0.9, 1.6, obj_scale);
	if (!textured_canopy) {
		float lump = apollo_noise(VERTEX.xz * 4.0 + VERTEX.y * 3.1 + instance_seed * 40.0) - 0.5;
		VERTEX += NORMAL * lump * 0.34 * big;
	}
	float weight = UV.y * max(VERTEX.y + 0.5, 0.0);
	if (!grass_blades) {
		weight = max(VERTEX.y + 0.5, 0.0);
	}
	// I fili d'erba sono ancorati al suolo: più alto il punto, più si piega.
	VERTEX.x += sin(phase + VERTEX.y * 2.0) * sway * weight;
	VERTEX.z += cos(phase * 0.8 + VERTEX.y * 2.0) * sway * weight * 0.6;
	local_height = VERTEX.y;
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float foliage_frost(vec3 n_up, float top, vec3 point) {
	float drift = apollo_noise(point.xz * 6.0 + point.y * 2.4);
	float dust = smoothstep(0.35, 0.82, n_up.y + drift * 0.37);
	return dust * smoothstep(0.25, 0.85, top + drift * 0.27);
}

void fragment() {
	if (textured_canopy) {
		vec3 base = (OUTPUT_IS_SRGB ? COLOR.rgb : apollo_to_linear(COLOR.rgb)) * foliage_tint;
		bool branch_card = UV2.x > 0.5;
		vec3 leaf_normal = branch_card ? normalize(crown_dir) : normalize(NORMAL);
		vec3 world_normal = normalize((INV_VIEW_MATRIX * vec4(leaf_normal, 0.0)).xyz);
		vec4 detail;
		vec3 mean = canopy_mean;
		if (branch_card) {
			detail = texture(branch_texture, UV);
			vec3 branch_mean = vec3(0.383, 0.515, 0.297);
			mean = OUTPUT_IS_SRGB ? branch_mean : apollo_to_linear(branch_mean);
		} else {
			vec2 uv = UV * vec2(max(2.0, floor(obj_scale * 2.0 + 0.5)), max(1.0, canopy_height * 2.0));
			uv += vec2(instance_seed, instance_seed * 2.23);
			if (hedge_wall) {
				vec3 n = abs(world_normal);
				uv = (n.y > 0.65 ? world_pos.xz : vec2(n.x > n.z ? world_pos.z : world_pos.x, world_pos.y)) * 1.7;
			}
			detail = texture(canopy_texture, uv);
		}
		const vec3 LUMA = vec3(0.2126, 0.7152, 0.0722);
		float leaf_tone = dot(detail.rgb, LUMA) / max(dot(mean, LUMA), 0.01);
		vec3 color_detail = mix(vec3(leaf_tone), detail.rgb / max(mean, vec3(0.022)), 0.23);
		float top = hedge_wall ? 0.72 : smoothstep(-0.49, 0.44, local_height);
		float clusters = apollo_noise(local_pos.xz * 4.2 + vec2(local_pos.y * 3.2, instance_seed * 9.0));
		float shade = mix(0.59, 0.98, top) * mix(0.72, 1.08, clusters);
		vec3 natural_green = mix(base, base * vec3(0.92, 0.93, 1.05), 0.6);
		ALBEDO = natural_green * mix(vec3(1.0), clamp(color_detail, vec3(0.20), vec3(1.60)), branch_card ? 0.79 : 0.94) * shade;
		float fringe = 1.0 - smoothstep(0.13, 0.46, abs(dot(leaf_normal, VIEW)));
		float edge_alpha = smoothstep(0.28, 0.60, leaf_tone);
		float close = 1.0 - smoothstep(18.0, 45.0, length(VERTEX));
		ALPHA = branch_card ? detail.a : mix(1.0, edge_alpha, hedge_wall ? 0.0 : fringe * close);
		ALPHA_SCISSOR_THRESHOLD = branch_card ? mix(0.31, 0.43, close) : 0.44;
		ROUGHNESS = fine_needles ? 0.88 : mix(0.88, 0.67, smoothstep(0.65, 1.42, leaf_tone));
		SPECULAR = 0.23;
		BACKLIGHT = base * vec3(0.17, 0.22, 0.06);
		NORMAL = leaf_normal;
		if (winter) {
			float snow = foliage_frost(world_normal, top, world_pos);
			vec3 powder = apollo_snow_color(world_pos.xz, OUTPUT_IS_SRGB);
			ALBEDO = mix(ALBEDO, powder, snow * 0.92);
			EMISSION = apollo_snow_ambient(powder, OUTPUT_IS_SRGB) * snow;
			ROUGHNESS = mix(ROUGHNESS, 0.92, snow);
		}
	} else {
		vec3 c = apollo_to_linear(COLOR.rgb);
		float big = smoothstep(0.9, 1.6, obj_scale);
		vec3 q = local_pos * obj_scale;

		// Solo il contorno della chioma viene sfrangiato (angolo radente): al centro la massa resta piena,
		// così non compaiono fori che lasciano vedere l'interno scuro.
		float leaf_a = apollo_noise(vec2(q.x + q.z * 0.8, q.y) * 9.0 + instance_seed * 31.0);
		float leaf_b = apollo_noise(vec2(q.z - q.x * 0.6, q.y + q.x * 0.5) * 21.0 + 5.0);
		float leaves = leaf_a * 0.55 + leaf_b * 0.45;
		float rim = clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0);
		float view_dist = length(VERTEX);
		// A distanza il ritaglio sfarfallerebbe: la chioma torna piena.
		float near_cut = 1.0 - smoothstep(60.0, 150.0, view_dist);
		float fringe = smoothstep(0.55, 1.0, pow(1.0 - rim, 1.4));
		float cut = fringe * 0.62 * big * near_cut;
		ALPHA = step(cut, leaves);
		ALPHA_SCISSOR_THRESHOLD = 0.5;

		// Ammassi di foglie: tasche in ombra e ciuffi illuminati a due scale, più granulosità della singola foglia.
		float clump_big = apollo_noise(vec2(q.x + q.z * 0.7, q.y + q.z * 0.3) * 1.7 + instance_seed * 17.0);
		float clump_small = apollo_noise(vec2(q.z - q.x * 0.5, q.y - q.x * 0.4) * 4.4 + 9.0);
		float clump_shade = mix(0.64, 1.12, clump_big * 0.6 + clump_small * 0.4);
		float speck_fade = 1.0 - smoothstep(10.0, 45.0, view_dist);
		float speck = apollo_hash(floor(vec2(q.x + q.z * 0.5, q.y + q.z * 0.5) * 16.0 + instance_seed * 13.0));
		clump_shade *= 1.0 + (speck - 0.5) * 0.28 * speck_fade;
		float inner = FRONT_FACING ? 1.0 : 0.42;
		float top = smoothstep(-0.5, 0.5, local_height);
		float shade = mix(0.62, 1.14, top) * inner * mix(1.0, clump_shade, big);
		// Variazione di colore per ciuffo di foglie e per pianta.
		vec3 tint = mix(vec3(0.86, 0.95, 0.80), vec3(1.10, 1.08, 0.84), leaf_a);
		c *= mix(vec3(1.0), tint, big) * (0.94 + instance_seed * 0.12);
		if (grass_blades) {
			c *= mix(0.73, 1.22, UV.x) * (0.72 + 0.45 * UV.y);
			c = mix(c, c * vec3(1.43, 1.18, 0.76), smoothstep(0.58, 1.0, UV.y) * smoothstep(0.68, 0.93, UV.x));
			shade = mix(shade, 0.90 + UV.y * 0.18, 0.66);
		}
		ALBEDO = c * shade;
		ROUGHNESS = 0.82;
		SPECULAR = 0.2;
		// Luce che attraversa le foglie sottili.
		BACKLIGHT = c * vec3(0.55, 0.62, 0.20) * 0.45 * big;
		// Normali arrotondate verso l'esterno della chioma: niente sfaccettature piatte.
		vec3 round_n = normalize(crown_dir);
		vec3 face_n = FRONT_FACING ? NORMAL : -NORMAL;
		NORMAL = normalize(mix(face_n, FRONT_FACING ? round_n : -round_n, 0.65 * big));
		if (winter) {
			vec3 up = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
			float snow = foliage_frost(up, top, world_pos);
			vec3 powder = apollo_snow_color(world_pos.xz, OUTPUT_IS_SRGB);
			ALBEDO = mix(ALBEDO, powder, snow * 0.94);
			EMISSION = apollo_snow_ambient(powder, OUTPUT_IS_SRGB) * snow;
		}
	}
}
