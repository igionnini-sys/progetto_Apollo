shader_type spatial;
render_mode diffuse_lambert_wrap;
// Prato naturale: macchie di colore a più scale, fili d'erba a grana fine vicino alla camera,
// zone secche e calpestate, minuscole margherite e, lontano, campi coltivati con solchi.
#include "res://assets/shaders/noise.gdshaderinc"
#include "res://assets/shaders/photo.gdshaderinc"

uniform vec3 grass_light : source_color = vec3(0.53, 0.67, 0.40);
uniform vec3 grass_dark : source_color = vec3(0.36, 0.49, 0.32);
uniform vec3 grass_dry : source_color = vec3(0.80, 0.78, 0.44);
uniform bool fields = false;
uniform float flowers = 1.0;

varying vec3 world_pos;
varying vec3 world_nrm;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_nrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

vec3 field_color(vec2 p) {
	// Appezzamenti rettangolari ruotati: grano, erba medica, terra arata.
	vec2 q = vec2(p.x * 0.94 + p.y * 0.34, -p.x * 0.34 + p.y * 0.94);
	vec2 cell = floor(q / vec2(70.0, 38.0));
	float pick = apollo_hash(cell);
	vec3 c = vec3(0.40, 0.60, 0.29);
	if (pick < 0.25) c = vec3(0.86, 0.74, 0.38);
	else if (pick < 0.45) c = vec3(0.55, 0.70, 0.30);
	else if (pick < 0.6) c = vec3(0.62, 0.50, 0.36);
	else if (pick < 0.8) c = vec3(0.46, 0.64, 0.30);
	// Solchi paralleli con andamento diverso per ogni appezzamento.
	float furrow_angle = apollo_hash(cell + 5.0) * 0.5;
	float rows = 0.5 + 0.5 * sin((q.x * cos(furrow_angle) + q.y * sin(furrow_angle)) * 2.2);
	float edge_x = min(fract(q.x / 70.0), 1.0 - fract(q.x / 70.0)) * 70.0;
	float edge_y = min(fract(q.y / 38.0), 1.0 - fract(q.y / 38.0)) * 38.0;
	float headland = 1.0 - smoothstep(0.0, 2.2, min(edge_x, edge_y));
	vec3 base = apollo_to_linear(c) * (0.88 + 0.12 * rows);
	return mix(base, base * vec3(0.82, 0.78, 0.66), headland * 0.5);
}

void fragment() {
	// Le siepi (facce verticali) usano coordinate orizzontali+quota, così le striature non si stirano.
	vec2 p = world_nrm.y > 0.6 ? world_pos.xz : vec2(world_pos.x + world_pos.z, world_pos.y);
	float distance_to_camera = length(CAMERA_POSITION_WORLD - world_pos);
	float detail = 1.0 - smoothstep(22.0, 75.0, distance_to_camera);
	float fine_fade = 1.0 - smoothstep(8.0, 40.0, distance_to_camera);
	float footprint = max(length(dFdx(p)), length(dFdy(p)));

	float large = apollo_fbm(p * 0.045);
	vec3 c = mix(grass_dark, grass_light, smoothstep(0.28, 0.72, large));
	// Chiazze medie: il prato non ha mai un colore uniforme.
	float mid = apollo_fbm(p * 0.31 + 5.3);
	c *= 0.84 + mid * 0.32;
	// Foto del prato (solo sul computer): fili, foglie e terra veri; i fili procedurali si attenuano.
	vec3 ground_normal = normalize(world_nrm);
	ApolloPhoto photo = apollo_photo(world_pos, ground_normal);
	float procedural_blades = 1.0 - 0.42 * photo.weight;
	c = mix(c, grass_dry, smoothstep(0.6, 0.8, apollo_fbm(p * 0.02 + 17.0)) * 0.45);
	// Ciuffi più chiari e rade zolle gialle seccate dal sole. Oltre il raggio di dettaglio il risultato non cambia,
	// quindi i calcoli si saltano (uscite anticipate esatte).
	if (detail > 0.0) {
		float sun_burn = smoothstep(0.66, 0.84, apollo_fbm(p * 0.7 + 23.0));
		c = mix(c, grass_dry * 0.92, sun_burn * 0.5 * detail);
	}

	// Terra battuta: macchie rade dove si cammina (conta anche per la ruvidità, a qualsiasi distanza).
	float soil = 0.0;
	float soil_zone = smoothstep(0.42, 0.66, apollo_noise(p * 0.07 + 3.0));
	if (soil_zone > 0.0) {
		soil = smoothstep(0.70, 0.82, apollo_fbm(p * 0.85 + 31.0)) * soil_zone;
		if (detail > 0.0) {
			vec3 soil_color = apollo_to_linear(vec3(0.43, 0.35, 0.26));
			c = mix(c, soil_color * (0.85 + apollo_noise(p * 9.0) * 0.3), soil * 0.7 * detail);
		}
	}

	// Ciuffi su scala decimetrica e fili fini con direzioni diverse nelle varie chiazze.
	if (detail > 0.0) {
		float clumps = apollo_noise(p * 8.5);
		float bent = smoothstep(0.27, 0.72, apollo_noise(p * 2.8));
		float blade_a = apollo_noise(vec2(p.x * 45.0 + p.y * 21.0, p.y * 14.0));
		float blade_b = apollo_noise(vec2(p.y * 48.0 - p.x * 17.0, p.x * 15.0) + 9.0);
		float blades = mix(blade_a, blade_b, bent);
		float blade_fade = (1.0 - smoothstep(0.015, 0.043, footprint)) * detail * procedural_blades;
		float tips = smoothstep(0.59, 0.88, blades) * blade_fade;
		float litter = apollo_noise(p * 33.0 + 14.0);
		c *= 1.0 + (clumps - 0.5) * 0.35 * detail + ((blades - 0.5) * 0.24 + (litter - 0.5) * 0.19) * blade_fade;
		c = mix(c, c * vec3(1.31, 1.22, 0.93), tips * (1.0 - soil));
	}
	// Trifoglio e fogliame minuto più chiaro, a macchie.
	if (fine_fade > 0.0) {
		float clover = smoothstep(0.62, 0.8, apollo_noise(p * 5.0 + 3.0)) * smoothstep(0.45, 0.7, apollo_noise(p * 0.5));
		c = mix(c, c * vec3(1.06, 1.14, 0.88), clover * 0.5 * fine_fade);
	}

	c *= max(photo.tint, vec3(0.49));
	if (fields) {
		c = mix(c, field_color(p), smoothstep(150.0, 260.0, length(p - CAMERA_POSITION_WORLD.xz)));
	}

	// Margherite sparse: puntini piccoli, attenuati con la distanza.
	vec2 grid = p * 1.6;
	vec2 cell = floor(grid);
	float h = apollo_hash(cell);
	vec2 offset = vec2(apollo_hash(cell + 3.1), apollo_hash(cell + 7.7)) - 0.5;
	float dot_mask = 1.0 - smoothstep(0.035, 0.06, length(fract(grid) - 0.5 - offset * 0.6));
	float flower = step(0.965, h) * dot_mask * fine_fade * flowers;
	vec3 petal = h > 0.99 ? vec3(0.95, 0.55, 0.65) : (h > 0.98 ? vec3(1.0, 0.85, 0.30) : vec3(0.98, 0.97, 0.92));
	c = mix(c, petal, flower);

#ifndef APOLLO_LIGHT
	// Micro-rilievo: il suolo non è un piano liscio (nella versione leggera si salta: a risoluzione ridotta non si legge).
	vec3 world_n = normalize(world_nrm);
	if (fine_fade > 0.0) {
		vec2 blades = p * 19.0;
		float height = apollo_noise(blades);
		float gx = apollo_noise(blades + vec2(0.32, 0.0)) - height;
		float gz = apollo_noise(blades + vec2(0.0, 0.32)) - height;
		float relief = fine_fade * procedural_blades * (1.0 - smoothstep(0.023, 0.058, footprint));
		world_n = normalize(world_n - vec3(gx, 0.0, gz) * 0.32 * relief);
	}
	world_n = apollo_photo_bumped(world_n, ground_normal, photo);
	NORMAL = normalize((VIEW_MATRIX * vec4(world_n, 0.0)).xyz);
#endif

	ALBEDO = c;
	ROUGHNESS = clamp(0.93 + photo.roughness - soil * 0.08, 0.5, 1.0);
	SPECULAR = 0.14;
}
