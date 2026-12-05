// Texture fotografiche CC0 (Poly Haven, vedi ASSET_CREDITS.md) per il computer: grana, rilievo e rugosità reali
// sotto le variazioni procedurali (macchie, sporco, fessure restano quelle di sempre).
// Le assegna Materials solo con Forward+ e fuori dal profilo mobile; con OpenGL (APOLLO_LIGHT) il codice non c'è.
// Livello Bassa (apollo_detail 0): spente. Ultra (3): seconda lettura ruotata contro la ripetizione visibile.
// Il colore della foto entra in modo relativo (foto / colore medio della foto): la tinta di ogni superficie resta
// quella procedurale e `photo_chroma` dice quanta variazione di colore della foto si vede (0 = solo luminosità).
// Va incluso dopo noise.gdshaderinc.
uniform sampler2D photo_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform sampler2D photo_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D photo_roughness : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool photo_enabled = false;
// Colore medio lineare e rugosità media della foto, calcolati sui file (vedi Materials.PHOTOS).
uniform vec3 photo_mean = vec3(0.5);
uniform float photo_mean_roughness = 0.8;
// Lato reale della foto in metri, intensità del colore, quota di colore, intensità del rilievo e della rugosità.
uniform float photo_size = 2.0;
uniform float photo_strength = 1.0;
uniform float photo_chroma = 1.0;
uniform float photo_bump = 1.0;
uniform float photo_rough_amount = 1.0;

struct ApolloPhoto {
	vec3 tint;      // moltiplicatore del colore procedurale (1 = invariato)
	vec3 normal;    // normale nel mondo con il rilievo della foto
	float roughness; // scarto da aggiungere alla rugosità procedurale
	float weight;   // 1 se la foto è attiva, 0 altrimenti
};

bool apollo_photo_active() {
#ifdef APOLLO_LIGHT
	return false;
#else
	return photo_enabled && apollo_detail > 0.5;
#endif
}

// Coordinate in metri senza dipendere dalle UV dei modelli: dall'alto per suoli e falde, lungo il muro per le facciate.
vec2 apollo_photo_uv(vec3 p, vec3 n) {
	if (abs(n.y) > 0.6) {
		return p.xz;
	}
	vec2 along = normalize(vec2(-n.z, n.x) + vec2(1e-5, 0.0));
	return vec2(dot(p.xz, along), -p.y);
}

#ifndef APOLLO_LIGHT
// Base tangente ricavata dalle derivate sullo schermo: vale per qualsiasi proiezione, anche specchiata.
// Colonne: dP/du, dP/dv, normale.
mat3 apollo_cotangent_frame(vec3 n, vec3 p, vec2 uv) {
	vec3 dp1 = dFdx(p);
	vec3 dp2 = dFdy(p);
	vec2 duv1 = dFdx(uv);
	vec2 duv2 = dFdy(uv);
	vec3 dp2perp = cross(dp2, n);
	vec3 dp1perp = cross(n, dp1);
	vec3 t = dp2perp * duv1.x + dp1perp * duv2.x;
	vec3 b = dp2perp * duv1.y + dp1perp * duv2.y;
	float scale = inversesqrt(max(max(dot(t, t), dot(b, b)), 1e-12));
	return mat3(t * scale, b * scale, n);
}

vec2 apollo_photo_normal_xy(vec2 uv) {
	// Normal map compressa a due canali (RG): la terza componente si ricostruisce.
	return texture(photo_normal, uv).xy * 2.0 - 1.0;
}
#endif

// p: posizione nel mondo; n: normale geometrica nel mondo (prima del rilievo procedurale).
ApolloPhoto apollo_photo(vec3 p, vec3 n) {
	ApolloPhoto r;
	r.tint = vec3(1.0);
	r.normal = n;
	r.roughness = 0.0;
	r.weight = 0.0;
#ifndef APOLLO_LIGHT
	if (!apollo_photo_active()) {
		return r;
	}
	vec2 uv_m = apollo_photo_uv(p, n);
	vec2 uv = uv_m / photo_size;
	vec3 albedo = texture(photo_albedo, uv).rgb;
	vec2 bump = apollo_photo_normal_xy(uv);
	float rough = texture(photo_roughness, uv).r;
	if (apollo_detail > 2.5) {
		// Ultra: seconda lettura ruotata e in scala diversa, mescolata a chiazze larghe qualche metro.
		const mat2 ROT = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8));
		vec2 uv2 = ROT * uv * 0.71 + vec2(0.37, 0.61);
		float m = smoothstep(0.3, 0.7, apollo_noise(uv_m * 0.07 + 5.0));
		// Il rilievo della seconda lettura va riportato negli assi della prima.
		vec2 bump2 = transpose(ROT) * apollo_photo_normal_xy(uv2);
		albedo = mix(albedo, texture(photo_albedo, uv2).rgb, m);
		bump = mix(bump, bump2, m);
		rough = mix(rough, texture(photo_roughness, uv2).r, m);
	}
	bump *= photo_bump;
	float bump_z = sqrt(max(1.0 - dot(bump, bump), 0.0));
	mat3 frame = apollo_cotangent_frame(n, p, uv);
	// Normal map in convenzione OpenGL: il verde punta verso l'alto dell'immagine, cioè verso v decrescente.
	r.normal = normalize(frame[0] * bump.x - frame[1] * bump.y + n * bump_z);
	vec3 ratio = albedo / max(photo_mean, vec3(0.001));
	const vec3 LUMA = vec3(0.2126, 0.7152, 0.0722);
	float luma_ratio = dot(albedo, LUMA) / max(dot(photo_mean, LUMA), 0.001);
	r.tint = mix(vec3(1.0), mix(vec3(luma_ratio), ratio, photo_chroma), photo_strength);
	r.roughness = (rough - photo_mean_roughness) * photo_rough_amount;
	r.weight = 1.0;
#endif
	return r;
}

// Somma il rilievo della foto a una normale già perturbata dal rilievo procedurale.
vec3 apollo_photo_bumped(vec3 bumped, vec3 geometric, ApolloPhoto photo) {
	return normalize(bumped + (photo.normal - geometric));
}
