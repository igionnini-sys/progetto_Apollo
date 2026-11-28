shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// Pavimentazione in lastre e autobloccanti con smusso 3D, fughe incassate e grana minerale.
#include "res://assets/shaders/noise.gdshaderinc"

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
	float h1 = apollo_hash(cell);
	float h2 = apollo_hash(cell + vec2(19.3, 7.1));
	float grain = (apollo_noise(world_pos.xz * 18.0) - 0.5) * 0.08 * fade;

	vec3 stone_tint = base_color * (0.89 + h1 * 0.17);
	stone_tint.r *= 0.97 + h2 * 0.06;
	stone_tint.b *= 1.03 - h2 * 0.06;
	vec3 mortar_color = base_color * 0.56;
	vec3 c = mix(stone_tint * (1.0 + grain), mortar_color, joint * 0.68 * fade);

	vec2 bevel = (edge_low - edge_high) * (1.0 - smoothstep(width, width * 3.2, min(f, 1.0 - f)));
	vec3 world_n = normalize(vec3(-bevel.x * 0.35 * fade, 1.0, -bevel.y * 0.35 * fade));
	NORMAL = normalize((VIEW_MATRIX * vec4(world_n, 0.0)).xyz);

	ALBEDO = c;
	ROUGHNESS = clamp(0.84 - h1 * 0.08 + joint * 0.14 * fade, 0.68, 0.98);
	SPECULAR = 0.32 * (1.0 - joint * 0.5 * fade);
}
