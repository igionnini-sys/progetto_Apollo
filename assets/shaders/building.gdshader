shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// Intonaco civile con grana a rilievo, patinatura alla base e corsi di muratura/mattoni.
#include "res://assets/shaders/noise.gdshaderinc"

varying vec3 world_pos;
varying vec3 world_nrm;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_nrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 c = apollo_to_linear(COLOR.rgb);
	float dist = length(CAMERA_POSITION_WORLD - world_pos);
	float fade = 1.0 - smoothstep(18.0, 72.0, dist);
	float close_fade = 1.0 - smoothstep(8.0, 32.0, dist);

	vec2 wall_uv = vec2(world_pos.x + world_pos.z, world_pos.y);
	float plaster = apollo_fbm(wall_uv * 1.15);
	float fine_stucco = apollo_noise(wall_uv * 14.0);
	c *= 0.91 + plaster * 0.15 + (fine_stucco - 0.5) * 0.06 * close_fade;

	vec2 brick = UV / vec2(0.68, 0.28);
	brick.x += mod(floor(brick.y), 2.0) * 0.5;
	vec2 cell = floor(brick);
	vec2 f = fract(brick);
	vec2 edge = min(f, 1.0 - f);
	vec2 aa = max(fwidth(brick), vec2(0.008));
	vec2 joints = 1.0 - smoothstep(vec2(0.018), vec2(0.018) + aa, edge);
	float joint_mask = max(joints.x, joints.y);
	float masonry = smoothstep(1.10, 1.30, COLOR.r / max(COLOR.g, 0.01));

	float cell_hash = apollo_hash(cell);
	c *= 1.0 + (cell_hash - 0.5) * 0.14 * masonry * fade;
	c = mix(c, c * 0.72, joint_mask * 0.45 * masonry * fade);

	// Corso leggero d'intonaco anche sulle facciate lisce e ombreggiatura umida vicino a terra.
	float course_line = 1.0 - smoothstep(0.0, 0.03, abs(fract(world_pos.y / 2.95) - 0.96));
	c *= 1.0 - course_line * 0.05 * (1.0 - masonry) * fade;
	float ground_ao = mix(0.74, 1.0, smoothstep(-0.05, 1.25, world_pos.y));
	c *= ground_ao;

	float gx = (apollo_noise(wall_uv * 14.0 + vec2(0.05, 0.0)) - apollo_noise(wall_uv * 14.0 - vec2(0.05, 0.0))) * 0.12 * close_fade;
	float gy = (apollo_noise(wall_uv * 14.0 + vec2(0.0, 0.05)) - apollo_noise(wall_uv * 14.0 - vec2(0.0, 0.05))) * 0.12 * close_fade;
	gy += (smoothstep(0.0, 0.06, f.y) - smoothstep(0.94, 1.0, f.y)) * 0.18 * masonry * fade;
	vec3 tangent_h = normalize(vec3(-world_nrm.z, 0.0, world_nrm.x));
	vec3 bumped = normalize(world_nrm + tangent_h * gx + vec3(0.0, gy, 0.0));
	NORMAL = normalize((VIEW_MATRIX * vec4(bumped, 0.0)).xyz);

	ALBEDO = c;
	ROUGHNESS = clamp(0.89 - plaster * 0.06 + joint_mask * 0.08 * masonry, 0.76, 0.97);
	SPECULAR = 0.24;
}
