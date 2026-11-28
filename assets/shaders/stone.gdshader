shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// Muratura in pietra e mattoni a vista con fughe di malta incassate, smusso 3D e grana.
#include "res://assets/shaders/noise.gdshaderinc"

varying vec3 world_pos;
varying vec3 world_nrm;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_nrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	// Passo più fitto sui pilastri in mattoni rossi, blocchi più ampi sugli zoccoli in pietra.
	float brick_mode = smoothstep(1.15, 1.38, COLOR.r / max(COLOR.g, 0.01));
	vec2 tile_size = mix(vec2(0.46, 0.21), vec2(0.24, 0.075), brick_mode);
	vec2 p = vec2(world_pos.x + world_pos.z, world_pos.y) / tile_size;
	p.x += mod(floor(p.y), 2.0) * 0.5;
	vec2 cell = floor(p);
	vec2 f = fract(p);
	vec2 edge = min(f, 1.0 - f);
	vec2 aa = max(fwidth(p), vec2(0.01));
	vec2 joint_w = mix(vec2(0.022, 0.035), vec2(0.045, 0.09), brick_mode);
	vec2 joints = 1.0 - smoothstep(joint_w, joint_w + aa, edge);
	float joint_mask = max(joints.x, joints.y);

	float dist = length(CAMERA_POSITION_WORLD - world_pos);
	float fade = 1.0 - smoothstep(16.0, 58.0, dist);
	float h1 = apollo_hash(cell);
	float grain = (apollo_noise(world_pos.xz * 26.0 + world_pos.y * 19.0) - 0.5) * 0.11 * fade;

	vec3 base = apollo_to_linear(COLOR.rgb);
	vec3 block_color = base * (0.87 + h1 * 0.22) * (1.0 + grain);
	vec3 mortar_color = mix(base * 0.65, vec3(0.58, 0.54, 0.47), brick_mode * 0.65);
	vec3 c = mix(block_color, mortar_color, joint_mask * 0.72 * fade);

	float bevel_y = (smoothstep(0.0, 0.14, f.y) - smoothstep(0.86, 1.0, f.y)) * (1.0 - joint_mask);
	NORMAL = normalize(NORMAL + vec3(0.0, bevel_y * 0.26 * fade, 0.0));

	ALBEDO = c;
	ROUGHNESS = clamp(0.86 - h1 * 0.08 + joint_mask * 0.10, 0.72, 0.97);
	SPECULAR = 0.26;
}
