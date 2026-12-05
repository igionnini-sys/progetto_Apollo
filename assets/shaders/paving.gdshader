shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// Pavimentazione in lastre e autobloccanti: smusso 3D, fughe sporche con erbe e muschio,
// lastre con tono e usura propri, macchie di umido, polvere e qualche gomma masticata.
#include "res://assets/shaders/noise.gdshaderinc"
#include "res://assets/shaders/photo.gdshaderinc"

uniform vec3 base_color : source_color = vec3(0.84, 0.81, 0.72);
uniform float tile = 0.7;

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 scale = vec2(tile, tile * 0.62);
	vec2 p = world_pos.xz / scale;
	p.x += mod(floor(p.y), 2.0) * 0.5;
	vec2 cell = floor(p);
	vec2 f = fract(p);
	vec2 width = fwidth(p) * 1.4 + 0.032;
	vec2 edge_low = smoothstep(vec2(0.0), width, f);
	vec2 edge_high = smoothstep(vec2(0.0), width, 1.0 - f);
	vec2 edges = edge_low * edge_high;
	float joint = 1.0 - edges.x * edges.y;

	float dist = length(CAMERA_POSITION_WORLD - world_pos);
	float fade = 1.0 - smoothstep(12.0, 48.0, dist);
	float mid_fade = 1.0 - smoothstep(30.0, 110.0, dist);
	float h1 = apollo_hash(cell);
	float h2 = apollo_hash(cell + vec2(19.3, 7.1));
	// Uscite anticipate esatte: grana e muschio contano solo entro il raggio di dettaglio e, per il muschio, nelle fughe.
	float grain = 0.0;
	if (fade > 0.0) {
		grain = (apollo_noise(world_pos.xz * 18.0) - 0.5) * 0.09 * fade;
	}

	// Ogni lastra ha il proprio tono e un po' di usura ai bordi.
	// Foto del calcestruzzo (solo sul computer): grana e rilievo reali dentro ogni lastra.
	ApolloPhoto photo = apollo_photo(world_pos, vec3(0.0, 1.0, 0.0));
	grain *= 1.0 - 0.7 * photo.weight;
	vec3 stone_tint = base_color * (0.86 + h1 * 0.20) * photo.tint;
	stone_tint.r *= 0.97 + h2 * 0.06;
	stone_tint.b *= 1.03 - h2 * 0.06;
	float wear_edge = (1.0 - min(min(f.x, 1.0 - f.x), min(f.y, 1.0 - f.y)) * 4.0);
	stone_tint *= 1.0 - clamp(wear_edge, 0.0, 1.0) * 0.06 * fade * h2;

	// Sporco a chiazze, umido e polvere su larga scala.
	float soil = apollo_fbm(world_pos.xz * 0.16 + 3.0);
	float wet = smoothstep(0.58, 0.8, apollo_fbm(world_pos.xz * 0.38 + 11.0));
	stone_tint *= 0.90 + soil * 0.16;
	stone_tint = mix(stone_tint, stone_tint * vec3(0.68, 0.70, 0.72), wet * 0.45 * mid_fade);

	vec3 mortar_color = base_color * 0.50;
	// Erbe e muschio nelle fughe, a zone; tracce di gomma masticata e macchie sulle lastre.
	if (joint > 0.0 && fade > 0.0) {
		float moss = smoothstep(0.62, 0.84, apollo_fbm(world_pos.xz * 0.9 + 21.0));
		mortar_color = mix(mortar_color, vec3(0.16, 0.22, 0.09), moss * 0.7);
	}
	float gum = step(0.992, apollo_hash(floor(world_pos.xz * 5.0) + 7.7)) * (1.0 - smoothstep(0.2, 0.35, length(fract(world_pos.xz * 5.0) - 0.5)));
	vec3 c = mix(stone_tint * (1.0 + grain), mortar_color, joint * 0.74 * fade);
	c = mix(c, c * 0.32, gum * fade * 0.8);

	vec2 bevel = (edge_low - edge_high) * (1.0 - smoothstep(width, width * 3.2, min(f, 1.0 - f)));
	vec3 world_n = normalize(vec3(-bevel.x * 0.38 * fade, 1.0, -bevel.y * 0.38 * fade));
	world_n = apollo_photo_bumped(world_n, vec3(0.0, 1.0, 0.0), photo);
	NORMAL = normalize((VIEW_MATRIX * vec4(world_n, 0.0)).xyz);

	ALBEDO = c * 0.96;
	ROUGHNESS = clamp(0.84 + photo.roughness - h1 * 0.10 + joint * 0.14 * fade - wet * 0.12, 0.60, 0.98);
	SPECULAR = 0.32 * (1.0 - joint * 0.5 * fade);
}
