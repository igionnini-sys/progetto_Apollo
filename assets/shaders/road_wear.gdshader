shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, diffuse_burley, specular_schlick_ggx;
// Usura sovrapposta all'asfalto, disegnata su quad semitrasparenti appena sopra la strada:
//   tipo 0 = tracce delle ruote, 1 = rappezzo di scavo, 2 = tombino in ghisa, 3 = caditoia.
// COLOR.r = tipo / 4, COLOR.g = seme; UV = metri dal centro (laterale, lungo la strada); UV2 = semi-lati in metri.
#include "res://assets/shaders/noise.gdshaderinc"

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float box_distance(vec2 q, vec2 half_size) {
	vec2 d = abs(q) - half_size;
	return max(d.x, d.y);
}

void fragment() {
	float kind = floor(COLOR.r * 4.0 + 0.5);
	float seed = COLOR.g;
	vec2 half_size = UV2;
	vec2 q = UV;
	float dist = length(CAMERA_POSITION_WORLD - world_pos);
	float far_fade = 1.0 - smoothstep(45.0, 95.0, dist);
	float fine_fade = 1.0 - smoothstep(8.0, 40.0, dist);
	vec2 p = world_pos.xz;

	vec3 albedo = vec3(0.05);
	float alpha = 0.0;
	float rough = 0.7;
	float spec = 0.35;
	float metal = 0.0;

	if (kind < 0.5) {
		// Tracce delle ruote: gomma lucidata e polvere spostata, a tratti più marcate.
		float across = 1.0 - smoothstep(0.2, 1.0, abs(q.x) / max(half_size.x, 0.01));
		float ends = 1.0 - smoothstep(0.82, 1.0, abs(q.y) / max(half_size.y, 0.01));
		float patchy = 0.45 + 0.55 * apollo_noise(vec2(q.y * 0.3, seed * 53.0));
		float grit = 0.8 + 0.2 * apollo_noise(p * 22.0);
		alpha = across * ends * patchy * grit * 0.62 * far_fade;
		albedo = vec3(0.035, 0.036, 0.04);
		rough = 0.5;
		spec = 0.55;
	} else if (kind < 1.5) {
		// Rappezzo: asfalto più scuro e liscio, bordo sigillato a bitume.
		float d = box_distance(q, half_size) + (apollo_noise(p * 16.0) - 0.5) * 0.05;
		float inside = 1.0 - smoothstep(-0.015, 0.0, d);
		float seam = 1.0 - smoothstep(0.0, 0.03, abs(d + 0.025));
		float grain = apollo_hash(floor(p * 70.0));
		albedo = vec3(0.085, 0.088, 0.094) * (0.85 + (apollo_noise(p * 5.0) - 0.5) * 0.3 + (grain - 0.5) * 0.3 * fine_fade);
		albedo = mix(albedo, vec3(0.015), seam * 0.9);
		alpha = max(inside * 0.4, seam * 0.8) * far_fade;
		rough = mix(0.72, 0.38, seam);
		spec = 0.3;
	} else if (kind < 2.5) {
		// Tombino: coperchio in ghisa con rilievo a rombi, anello esterno più chiaro e alone di asfalto rifatto.
		float r = length(q) / max(half_size.x, 0.01);
		float lid = 1.0 - smoothstep(0.93, 1.0, r);
		float frame = smoothstep(0.84, 0.88, r) * lid;
		float diamonds = step(0.5, fract((q.x + q.y) * 16.0)) * step(0.5, fract((q.x - q.y) * 16.0));
		albedo = mix(vec3(0.055, 0.055, 0.058) * (0.8 + diamonds * 0.55), vec3(0.14, 0.14, 0.15), frame);
		float halo = (1.0 - smoothstep(1.0, 1.45, r)) * 0.55;
		alpha = max(lid, halo * (1.0 - lid) * 0.6) * far_fade;
		albedo = mix(vec3(0.05), albedo, lid);
		rough = 0.5;
		spec = 0.6;
		metal = 0.5 * lid;
	} else {
		// Caditoia: telaio e feritoie lunghe che portano l'acqua al pozzetto.
		float d = box_distance(q, half_size);
		float inside = 1.0 - smoothstep(-0.01, 0.0, d);
		vec2 grid = q / half_size;
		float slot = step(0.18, fract(grid.x * 4.5 + 0.5)) * step(abs(grid.y), 0.78) * step(abs(grid.x), 0.86);
		albedo = mix(vec3(0.012), vec3(0.09, 0.09, 0.095), slot);
		alpha = inside * far_fade;
		rough = 0.55;
		spec = 0.5;
		metal = 0.45 * slot;
	}
	ALBEDO = albedo;
	ALPHA = alpha;
	ROUGHNESS = rough;
	SPECULAR = spec;
	METALLIC = metal;
}
