shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// Asfalto: inerte a grana grossa e fine, rappezzi, polvere, macchie d'olio, reticolo di fessure
// nelle zone ammalorate e sigillature di bitume lunghe e sottili.
#include "res://assets/shaders/noise.gdshaderinc"
#include "res://assets/shaders/photo.gdshaderinc"

uniform vec3 base_color : source_color = vec3(0.36, 0.39, 0.42);
uniform float wear = 0.0;

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = world_pos.xz;
	float dist = length(CAMERA_POSITION_WORLD - world_pos);
	float close_detail = 1.0 - smoothstep(14.0, 55.0, dist);
	float mid_detail = 1.0 - smoothstep(25.0, 110.0, dist);
	float grain_fade = 1.0 - smoothstep(4.0, 20.0, dist);

	float patches = apollo_fbm(p * 0.075);
	float repair = smoothstep(0.50, 0.76, apollo_fbm(p * 0.22 + vec2(4.7, 9.1)));
	float coarse = apollo_noise(p * 7.5);
	float fine = apollo_noise(p * 28.0);
	float aggregate = apollo_hash(floor(p * 90.0));
	float pebble = smoothstep(0.7, 0.95, apollo_hash(floor(p * 34.0)));

	// Foto dell'asfalto (solo sul computer): con la grana vera quella procedurale fine si attenua.
	ApolloPhoto photo = apollo_photo(world_pos, vec3(0.0, 1.0, 0.0));
	float procedural_grain = 1.0 - 0.75 * photo.weight;
	vec3 c = base_color * (0.82 + patches * 0.26) * photo.tint;
	c = mix(c, c * vec3(0.86, 0.87, 0.90), repair * 0.32 * mid_detail);
	c *= 1.0 + ((coarse - 0.5) * 0.12 + (fine - 0.5) * 0.10) * close_detail * procedural_grain;
	c *= 1.0 + ((aggregate - 0.5) * 0.18 * grain_fade + pebble * 0.07 * close_detail) * procedural_grain;

	// Polvere e sabbia chiara accumulate a chiazze; olio dei motori più scuro e lucido.
	// Uscite anticipate esatte: dove la maschera è nulla il risultato non cambia.
	if (mid_detail > 0.0) {
		float dust = smoothstep(0.6, 0.85, apollo_fbm(p * 0.35 + vec2(2.0, 8.0)));
		c = mix(c, c * vec3(1.12, 1.10, 1.05) + 0.015, dust * 0.28 * mid_detail);
	}
	float oil = 0.0;
	float oil_zone = smoothstep(0.45, 0.7, apollo_noise(p * 0.11));
	if (oil_zone > 0.0) {
		oil = smoothstep(0.74, 0.86, apollo_fbm(p * 0.8 + vec2(40.0, 3.0))) * oil_zone;
		c = mix(c, c * vec3(0.56, 0.54, 0.52), oil * 0.65 * mid_detail);
	}

	float crazing = 0.0;
	float sealed = 0.0;
	if (wear > 0.0) {
		// Pelle di coccodrillo: fessure sottili solo dove l'asfalto è ammalorato.
		float zone = smoothstep(0.60, 0.80, apollo_fbm(p * 0.09 + vec2(11.0, 2.0))) * wear;
		if (zone > 0.01 && close_detail > 0.01) {
			float edge = apollo_cell_edge(p * 1.7 + apollo_noise(p * 1.3) * 0.4);
			float lines = 1.0 - smoothstep(0.014, 0.04 + fwidth(edge) * 1.2, edge);
			crazing = lines * zone * close_detail;
		}
		// Sigillatura a bitume: nastro scuro largo ~1,5 cm. Il campo di rumore viene diviso per il suo gradiente
		// misurato nel mondo, così lo spessore resta costante e non diventa una chiazza dove il campo è piatto.
#ifdef APOLLO_LIGHT
		// Versione leggera: il nastro (1,5 cm) si distingue solo da vicino.
		if (mid_detail > 0.01 && dist < 40.0) {
#else
		if (mid_detail > 0.01) {
#endif
			vec2 q = p * 0.55 + 8.0;
			float run = apollo_fbm(q);
			float e = 0.02;
			vec2 grad = vec2(apollo_fbm(q + vec2(e, 0.0)) - run, apollo_fbm(q + vec2(0.0, e)) - run) / (e / 0.55);
			float meters = abs(run - 0.5) / max(length(grad), 0.05);
			// Spezzata in tratti: le sigillature reali sono segmenti, non anelli chiusi.
			float broken = smoothstep(0.50, 0.68, apollo_noise(p * 0.9 + 40.0));
			float seal = (1.0 - smoothstep(0.006, 0.014 + fwidth(meters) * 0.8, meters)) * smoothstep(0.50, 0.68, apollo_noise(p * 0.12 + 3.0)) * broken;
			sealed = seal * wear * mid_detail;
		}
	}
	c = mix(c, c * 0.30, crazing * 0.85);
	c = mix(c, c * vec3(0.40, 0.40, 0.41), sealed * 0.8);

	// Il rilievo fine (nella versione leggera si salta) perturba la normale; senza, resta verso l'alto come sempre.
	vec3 world_n = vec3(0.0, 1.0, 0.0);
#ifndef APOLLO_LIGHT
	if (close_detail > 0.0) {
		float gx = apollo_noise(p * 14.0 + vec2(0.06, 0.0)) - apollo_noise(p * 14.0 - vec2(0.06, 0.0));
		float gz = apollo_noise(p * 14.0 + vec2(0.0, 0.06)) - apollo_noise(p * 14.0 - vec2(0.0, 0.06));
		world_n = normalize(vec3(gx * 0.18 * close_detail * procedural_grain, 1.0, gz * 0.18 * close_detail * procedural_grain));
	}
#endif
	world_n = apollo_photo_bumped(world_n, vec3(0.0, 1.0, 0.0), photo);
	NORMAL = normalize((VIEW_MATRIX * vec4(world_n, 0.0)).xyz);

	ALBEDO = c;
	ROUGHNESS = clamp(0.86 + photo.roughness - patches * 0.10 - repair * 0.08 - oil * 0.28 - sealed * 0.22 - crazing * 0.1 + (fine - 0.5) * 0.08 * close_detail, 0.5, 0.95);
	SPECULAR = 0.36 + pebble * 0.16 * close_detail + sealed * 0.1;
}
