shader_type sky;
// Cielo con sole, nuvole statiche e profilo cartoon delle Alpi a nord-ovest.
// Con `night` = 1 (missione di Natale) diventa notturno: stelle, Via Lattea, luna con mari e alone,
// nuvole scure illuminate dalla luna e bagliore della città all'orizzonte; nessun disco del sole.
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
uniform float night = 0.0;
uniform bool sunset = false;
// Direzione della luna disegnata (verso il cielo); la luce della luna resta la DirectionalLight.
uniform vec3 moon_direction = vec3(0.0, 0.25, -1.0);
uniform vec3 moon_color : source_color = vec3(0.93, 0.95, 1.0);

// Stelle su una griglia di celle attorno alla direzione di vista: al massimo una per cella, fisse.
vec3 apollo_stars(vec3 dir) {
	vec3 p = dir * 300.0;
	vec3 cell = floor(p);
	vec2 key = cell.xy + vec2(cell.z * 37.17, cell.z * 11.71);
	float h = apollo_hash(key);
	if (h < 0.975) {
		return vec3(0.0);
	}
	vec3 offset = vec3(apollo_hash(key + 3.1), apollo_hash(key + 7.7), apollo_hash(key + 12.3)) * 0.6 + 0.2;
	float d = length(fract(p) - offset);
	float strength = (h - 0.975) / 0.025;
	float size = 0.16 + strength * 0.16;
	float glow = 1.0 - smoothstep(0.0, size, d);
	float tone = apollo_hash(key + 21.0);
	vec3 tint = tone < 0.3 ? vec3(0.75, 0.85, 1.0) : (tone > 0.85 ? vec3(1.0, 0.88, 0.70) : vec3(1.0));
	return tint * glow * (0.35 + strength * strength * 1.6);
}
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
	float sunward = 0.0;
	if (sunset) {
		sunward = pow(max(dot(dir, LIGHT0_DIRECTION), 0.0), 3.0);
		float horizon_glow = 1.0 - smoothstep(0.0, 0.32, y);
		col = mix(col, sun_color * 1.35, sunward * horizon_glow * 0.7);
	}
	if (night > 0.0) {
		// Notte: bagliore caldo e basso delle luci della città, poi luna, stelle e Via Lattea sotto le nuvole.
		col += vec3(0.11, 0.075, 0.045) * (1.0 - smoothstep(0.0, 0.14, y)) * night;
		vec3 moon_dir = normalize(moon_direction);
		float facing = dot(dir, moon_dir);
		if (!AT_CUBEMAP_PASS && y > 0.0) {
			float sky_fade = smoothstep(0.02, 0.22, y) * night;
			// Via Lattea: fascia larga e irregolare, appena visibile.
			float band = exp(-pow(dot(dir, normalize(vec3(0.55, 0.35, 0.76))) / 0.2, 2.0));
			col += vec3(0.05, 0.055, 0.075) * band * apollo_fbm(dir.xz / (y + 0.3) * 3.0 + 7.0) * sky_fade;
			// Niente stelle vicino alla luna, dove il cielo è schiarito.
			col += apollo_stars(dir) * sky_fade * (1.0 - smoothstep(0.985, 0.998, facing));
		}
		// Luna piena (raggio apparente circa 1,6°, più grande del vero per lo stile cartoon) con mari più scuri.
		float disk = smoothstep(0.99955, 0.99964, facing);
		if (disk > 0.0) {
			vec3 side = normalize(cross(moon_dir, vec3(0.0, 1.0, 0.0)));
			vec3 up = cross(side, moon_dir);
			vec2 local = vec2(dot(dir, side), dot(dir, up)) / 0.028;
			float maria = smoothstep(0.45, 0.7, apollo_fbm(local * 2.2 + 5.0));
			float limb = 1.0 - dot(local, local) * 0.25;
			col = mix(col, moon_color * (1.0 - maria * 0.28) * (0.85 + 0.15 * limb) * 1.6, disk * night);
		}
		// Alone stretto e ampio diffuso dalla foschia.
		col += moon_color * (pow(max(facing, 0.0), 900.0) * 0.35 + pow(max(facing, 0.0), 40.0) * 0.05) * night * (AT_CUBEMAP_PASS ? 0.4 : 1.0);
	}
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
		if (sunset) {
			cloud_col *= mix(vec3(0.53, 0.40, 0.58), vec3(1.0, 0.58, 0.40), sunward);
		}
		// Di notte le nuvole sono scure, azzurrate dalla luna e scaldate dal basso dalle luci della città.
		cloud_col = mix(cloud_col, cloud_col * vec3(0.13, 0.15, 0.21) + vec3(0.025, 0.018, 0.012) * (1.0 - thick), night);
		// Bordo luminoso dove la nuvola si assottiglia davanti al sole.
		float edge = (1.0 - thick) * cloud;
		cloud_col += mix(sun_color, moon_color * 0.25, night) * pow(max(dot(dir, night > 0.5 ? normalize(moon_direction) : LIGHT0_DIRECTION), 0.0), 8.0) * edge * 0.35;
		// Cirri alti e sottili, stirati lungo una direzione.
		vec2 cirrus_plane = vec2(plane.x * 0.45 + plane.y * 0.1, plane.y * 2.6);
		float cirrus = smoothstep(0.55, 0.9, apollo_fbm(cirrus_plane * 0.9 + vec2(31.0, 5.0))) * smoothstep(0.08, 0.35, y) * 0.28;
		vec3 cirrus_color = sunset ? mix(vec3(0.59, 0.42, 0.53), sun_color, sunward) : vec3(1.0);
		col = mix(col, mix(cirrus_color, vec3(0.16, 0.18, 0.25), night), cirrus);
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
	if (LIGHT0_ENABLED && night < 0.5) {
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
