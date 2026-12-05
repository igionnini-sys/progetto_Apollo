// Rumore procedurale condiviso: nessuna texture esterna.
// Con il renderer Compatibility (OpenGL: Android e ripiego sui PC senza Vulkan) gli shader usano la versione leggera,
// definita da APOLLO_LIGHT: meno ottave e senza i dettagli più fini, che a risoluzione ridotta non si vedono ma
// costano decine di valutazioni di rumore per pixel. Con Forward+ e Mobile il ramo originale resta invariato.
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
#define APOLLO_LIGHT
#endif
// Dettaglio scelto dal livello grafico del computer (GraphicsLevels): 0 Bassa, 1 Media, 2 Alta, 3 Ultra.
// Con APOLLO_LIGHT non conta: OpenGL usa sempre la versione leggera.
global uniform float apollo_detail;
// Hash senza seno: stabile rispetto agli arrotondamenti dei compilatori GPU,
// quindi i valori ai vertici delle celle coincidono da entrambi i lati (niente gradini).
float apollo_hash(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float apollo_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(apollo_hash(i), apollo_hash(i + vec2(1.0, 0.0)), u.x),
		mix(apollo_hash(i + vec2(0.0, 1.0)), apollo_hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

float apollo_fbm(vec2 p) {
	float value = 0.0;
	float amplitude = 0.5;
#ifdef APOLLO_LIGHT
	// Due ottave riportate sull'intervallo delle quattro (0,9375 / 0,75): stesso campo di valori, meno dettaglio fine.
	for (int i = 0; i < 2; i++) {
		value += amplitude * apollo_noise(p);
		p = p * 2.03 + vec2(13.1, 7.7);
		amplitude *= 0.5;
	}
	return value * 1.25;
#else
	// Bassa: 2 ottave come OpenGL; Media e Alta: 4 (l'originale); Ultra: 6. Il risultato è riportato sempre
	// sull'intervallo delle 4 ottave (0,9375), così soglie e colori degli shader non cambiano.
	int octaves = apollo_detail < 0.5 ? 2 : (apollo_detail > 2.5 ? 6 : 4);
	for (int i = 0; i < 6; i++) {
		if (i >= octaves) {
			break;
		}
		value += amplitude * apollo_noise(p);
		p = p * 2.03 + vec2(13.1, 7.7);
		amplitude *= 0.5;
	}
	// Dopo il ciclo amplitude vale 0,5^(ottave+1): la somma delle ampiezze è 1 - 2 · amplitude.
	return octaves == 4 ? value : value * 0.9375 / (1.0 - 2.0 * amplitude);
#endif
}

vec3 apollo_to_linear(vec3 c) {
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), c));
}

// Distanza dal bordo delle celle di Voronoi (F2 - F1): vale 0 sulle giunzioni e cresce verso il centro.
// Usata per reticoli di fessure ("pelle di coccodrillo") e per le zolle.
float apollo_cell_edge(vec2 p) {
	vec2 n = floor(p);
	vec2 f = fract(p);
	float d1 = 8.0;
	float d2 = 8.0;
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			vec2 g = vec2(float(i), float(j));
			vec2 o = vec2(apollo_hash(n + g), apollo_hash(n + g + 17.31));
			float d = length(g + o - f);
			if (d < d1) {
				d2 = d1;
				d1 = d;
			} else if (d < d2) {
				d2 = d;
			}
		}
	}
	return d2 - d1;
}
