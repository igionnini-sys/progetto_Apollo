shader_type sky;
// Cielo del mattino con sole, nuvole statiche e profilo cartoon delle Alpi a nord-ovest.
// Nessun uso di TIME: la radianza resta economica e stabile.
#include "res://assets/shaders/noise.gdshaderinc"

uniform vec3 top_color : source_color = vec3(0.015, 0.55, 0.66);
uniform vec3 horizon_color : source_color = vec3(0.42, 0.78, 0.79);
uniform vec3 ground_color : source_color = vec3(0.57, 0.72, 0.67);
uniform vec3 mountain_color : source_color = vec3(0.22, 0.57, 0.62);
uniform vec3 hill_color : source_color = vec3(0.32, 0.61, 0.57);
uniform vec3 snow_color : source_color = vec3(0.97, 0.98, 1.0);
uniform vec3 sun_color : source_color = vec3(1.0, 0.93, 0.78);
uniform float cloud_amount = 0.48;
uniform float mountain_scale = 1.0;
// Quanto il cielo letto dall'illuminazione globale di Ultra perde il blu (0 = invariato, 1 = grigio caldo).
const float GI_SKY_NEUTRAL = 0.6;

float ridge_profile(float azimuth, float frequency, float seed) {
	vec2 ring = vec2(cos(azimuth), sin(azimuth)) * frequency + seed;
	float n = apollo_fbm(ring);
	float sharp = 1.0 - abs(apollo_noise(ring * 2.7) * 2.0 - 1.0);
	return n * 0.7 + sharp * 0.3;
}

void sky() {
	vec3 dir = normalize(EYEDIR);
	float y = dir.y;
	vec3 col = mix(horizon_color, top_color, pow(clamp(y * 1.5, 0.0, 1.0), 0.55));
	// Foschia densa vicino all'orizzonte: la polvere diffonde la luce e schiarisce il cielo.
	col = mix(col, horizon_color * 1.04, (1.0 - smoothstep(0.0, 0.16, y)) * 0.55);
	col = mix(col, ground_color, smoothstep(0.0, -0.12, y));
	// Nord = -Z nella proiezione locale; ovest = -X.
	float azimuth = atan(dir.x, -dir.z);
	// Le creste (profili solo dell'azimut) restano sotto 0,24 sopra l'orizzonte: più in alto non servono.
#ifdef APOLLO_LIGHT
	bool low = y < 0.24;
#else
	bool low = true;
#endif
	float alps = 0.0;
	float hills = 0.0;
	float far_ridge = 0.0;
	if (low) {
		float alps_mask = smoothstep(-2.3, -1.6, azimuth) * (1.0 - smoothstep(0.35, 0.9, azimuth));
		alps = (0.02 + pow(ridge_profile(azimuth, 4.0, 3.0), 1.8) * 0.21) * alps_mask * mountain_scale;
		float hills_mask = smoothstep(1.3, 2.0, abs(azimuth));
		hills = (0.006 + ridge_profile(azimuth, 2.0, 11.0) * 0.03) * hills_mask;
		far_ridge = 0.004 + ridge_profile(azimuth, 6.0, 23.0) * 0.012;
	}
	if (y > -0.02) {
		float clouds_mask = smoothstep(0.02, 0.12, y);
		vec2 plane = dir.xz / (y + 0.18);
		// Cumuli: densità di base e densità spostata verso il sole per ombreggiare i fianchi.
		float density = apollo_fbm(plane * 1.4 + vec2(4.0, 1.0));
		vec2 sun_shift = normalize(LIGHT0_DIRECTION.xz + vec2(0.0001)) * 0.07;
		float density_sun = apollo_fbm(plane * 1.4 + vec2(4.0, 1.0) + sun_shift * 6.0);
		float cloud = smoothstep(1.0 - cloud_amount * 0.75, 1.0 - cloud_amount * 0.35, density) * clouds_mask;
		float lit = clamp(0.62 + (density - density_sun) * 4.2, 0.0, 1.0);
		float thick = smoothstep(0.5, 0.85, density);
		vec3 shadow_col = mix(vec3(0.66, 0.73, 0.80), vec3(0.50, 0.57, 0.67), thick);
		vec3 lit_col = vec3(1.0, 0.98, 0.93);
		vec3 cloud_col = mix(shadow_col, lit_col, lit);
		// Bordo luminoso dove la nuvola si assottiglia davanti al sole.
		float edge = (1.0 - thick) * cloud;
		cloud_col += sun_color * pow(max(dot(dir, LIGHT0_DIRECTION), 0.0), 8.0) * edge * 0.35;
		// Cirri alti e sottili, stirati lungo una direzione.
		vec2 cirrus_plane = vec2(plane.x * 0.45 + plane.y * 0.1, plane.y * 2.6);
		float cirrus = smoothstep(0.55, 0.9, apollo_fbm(cirrus_plane * 0.9 + vec2(31.0, 5.0))) * smoothstep(0.08, 0.35, y) * 0.28;
		col = mix(col, vec3(1.0), cirrus);
		col = mix(col, cloud_col, cloud * 0.95);
		if (low) {
			if (y < far_ridge) {
				col = mix(col, mix(mountain_color, horizon_color, 0.55), 0.8);
			}
			// Quota neve fissa, appena ondulata: imbiancate solo le cime più alte.
			float snowline = (0.07 + (apollo_fbm(vec2(azimuth * 9.0, 1.0)) - 0.5) * 0.014) * mountain_scale;
			if (y < alps) {
				float snow = smoothstep(snowline, snowline + 0.003, y);
				vec3 rock = mix(mountain_color, horizon_color, 0.5 - 0.25 * smoothstep(0.0, alps, y));
				col = mix(rock, mix(snow_color, horizon_color, 0.18), snow);
			}
			// Seconda catena più vicina e più scura, per dare profondità.
			float alps_mask = smoothstep(-2.3, -1.6, azimuth) * (1.0 - smoothstep(0.35, 0.9, azimuth));
			float near_range = (0.008 + pow(ridge_profile(azimuth, 2.6, 9.0), 2.3) * 0.11) * alps_mask * mountain_scale;
			if (y < near_range) {
				float snow = smoothstep(snowline + 0.004, snowline + 0.007, y);
				vec3 rock = mix(mountain_color * 0.82, horizon_color, 0.32 - 0.2 * smoothstep(0.0, near_range, y));
				col = mix(rock, mix(snow_color, horizon_color, 0.08), snow);
			}
			if (y < hills) {
				col = mix(hill_color, horizon_color, 0.35);
			}
		}
	}
	if (LIGHT0_ENABLED) {
		float facing = max(dot(dir, LIGHT0_DIRECTION), 0.0);
		float disk = smoothstep(0.99955, 0.9998, facing);
		// Disco, alone stretto e ampio bagliore caldo (diffusione di Mie) attorno al sole.
		col += sun_color * (disk * 6.0 + pow(facing, 220.0) * 0.6 + pow(facing, 12.0) * 0.12 + pow(facing, 3.0) * 0.05) * (AT_CUBEMAP_PASS ? 0.4 : 1.0);
	}
#ifndef APOLLO_LIGHT
	// Ultra: l'illuminazione globale (SDFGI) legge il cielo dalla cubemap della radianza, senza la tinta calda della
	// luce ambiente usata negli altri livelli: lì il cielo diventa più neutro e caldo, così le ombre non virano al blu.
	if (AT_CUBEMAP_PASS && apollo_detail > 2.5) {
		float luma = dot(col, vec3(0.2126, 0.7152, 0.0722));
		col = mix(col, luma * vec3(1.02, 1.0, 0.96), GI_SKY_NEUTRAL);
	}
#endif
	COLOR = col;
}
