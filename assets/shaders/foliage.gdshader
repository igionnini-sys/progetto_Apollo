shader_type spatial;
render_mode diffuse_lambert_wrap, cull_disabled;
// Fogliame: le chiome grandi diventano ammassi di foglie con contorno irregolare (ritaglio procedurale),
// ombre interne, luce in controluce attraverso le foglie e oscillazione nel vento.
// Gli oggetti piccoli (fiori, ciuffi, siepi basse) restano pieni.
#include "res://assets/shaders/noise.gdshaderinc"

uniform float sway = 0.035;

varying float local_height;
varying vec3 local_pos;
varying float obj_scale;
varying vec3 crown_dir;
varying float instance_seed;

void vertex() {
	vec3 origin = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float phase = TIME * 1.3 + origin.x * 0.21 + origin.z * 0.17;
	obj_scale = length(MODEL_MATRIX[0].xyz);
	instance_seed = apollo_hash(origin.xz * 0.37);
	local_pos = VERTEX;
	crown_dir = normalize(MODELVIEW_NORMAL_MATRIX * normalize(VERTEX + vec3(0.0001)));
	// Chioma irregolare: i vertici si spostano lungo la normale con rumore stabile per istanza.
	float big = smoothstep(0.9, 1.6, obj_scale);
	float lump = apollo_noise(VERTEX.xz * 4.0 + VERTEX.y * 3.1 + instance_seed * 40.0) - 0.5;
	VERTEX += NORMAL * lump * 0.34 * big;
	float weight = max(VERTEX.y + 0.5, 0.0);
	// I fili d'erba sono ancorati al suolo: più alto il punto, più si piega.
	VERTEX.x += sin(phase + VERTEX.y * 2.0) * sway * weight;
	VERTEX.z += cos(phase * 0.8 + VERTEX.y * 2.0) * sway * weight * 0.6;
	local_height = VERTEX.y;
}

void fragment() {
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
	ALBEDO = c * shade;
	ROUGHNESS = 0.82;
	SPECULAR = 0.2;
	// Luce che attraversa le foglie sottili.
	BACKLIGHT = c * vec3(0.55, 0.62, 0.20) * 0.45 * big;
	// Normali arrotondate verso l'esterno della chioma: niente sfaccettature piatte.
	vec3 round_n = normalize(crown_dir);
	vec3 face_n = FRONT_FACING ? NORMAL : -NORMAL;
	NORMAL = normalize(mix(face_n, FRONT_FACING ? round_n : -round_n, 0.65 * big));
}
