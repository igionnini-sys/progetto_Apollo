shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// Intonaco civile invecchiato: frattazzo a rilievo, ridipinture a zone, colature sotto i marcapiani,
// umidità di risalita con efflorescenze, lacune che lasciano vedere il laterizio e fessure sottili.
#include "res://assets/shaders/noise.gdshaderinc"
#include "res://assets/shaders/photo.gdshaderinc"

// Muri che scendono sotto il piano della città (trincea del sottopasso): la quota da cui partono umidità,
// schizzi e corsi d'intonaco arriva in UV.y (metri sopra l'asfalto) invece che dalla quota del mondo.
uniform bool height_from_uv = false;
// 0 sul calcestruzzo: niente lacune che mostrano il laterizio.
uniform float brick_chips = 1.0;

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
	float mid_fade = 1.0 - smoothstep(40.0, 160.0, dist);

	vec2 wall_uv = vec2(world_pos.x + world_pos.z, world_pos.y);
	float wall_y = height_from_uv ? UV.y : world_pos.y;

	vec2 brick = UV / vec2(0.68, 0.28);
	brick.x += mod(floor(brick.y), 2.0) * 0.5;
	vec2 cell = floor(brick);
	vec2 f = fract(brick);
	vec2 edge = min(f, 1.0 - f);
	vec2 aa = max(fwidth(brick), vec2(0.008));
	vec2 joints = 1.0 - smoothstep(vec2(0.018), vec2(0.018) + aa, edge);
	float joint_mask = max(joints.x, joints.y);
	float masonry = smoothstep(1.10, 1.30, COLOR.r / max(COLOR.g, 0.01));
	float plain_wall = 1.0 - masonry;

	// Ridipinture a zone e tono caldo a chiazze: le facciate non hanno un colore unico.
	float repaint = apollo_noise(wall_uv * vec2(0.22, 0.30) + 3.0) * 0.6 + apollo_noise(wall_uv * vec2(0.9, 1.1) + 7.0) * 0.4;
	c *= 0.92 + repaint * 0.16;
	float warm = smoothstep(0.55, 0.75, apollo_noise(wall_uv * 0.17 + 9.0));
	c = mix(c, c * vec3(1.05, 1.0, 0.93), warm * 0.5 * plain_wall);

	// Foto dell'intonaco (solo sul computer): piena sulle facciate lisce, leggera sulla muratura a vista.
	vec3 wall_normal = normalize(world_nrm);
	ApolloPhoto photo = apollo_photo(world_pos, wall_normal);
	float photo_share = 0.25 + 0.75 * plain_wall;
	c *= mix(vec3(1.0), photo.tint, photo_share);

	// Grana dell'intonaco a frattazzo.
	float plaster = apollo_fbm(wall_uv * 1.15);
	float trowel = apollo_noise(wall_uv * vec2(3.4, 2.7) + 21.0);
#ifdef APOLLO_LIGHT
	// Versione leggera (OpenGL mobile): senza grana fine né rilievo, invisibili a risoluzione ridotta.
	c *= 0.93 + plaster * 0.10 + (trowel - 0.5) * 0.09 * fade;
#else
	float stucco = apollo_noise(wall_uv * 14.0);
	c *= 0.93 + plaster * 0.10 + (trowel - 0.5) * 0.09 * fade + (stucco - 0.5) * 0.07 * close_fade * (1.0 - 0.7 * photo.weight);
#endif

	float cell_hash = apollo_hash(cell);
	c *= 1.0 + (cell_hash - 0.5) * 0.14 * masonry * fade;
	c = mix(c, c * 0.72, joint_mask * 0.45 * masonry * fade);

	// Corso leggero d'intonaco anche sulle facciate lisce.
	float floor_pos = wall_y / 2.95;
	float course_line = 1.0 - smoothstep(0.0, 0.03, abs(fract(floor_pos) - 0.96));
	c *= 1.0 - course_line * 0.05 * plain_wall * fade;

	// Colature: strisce verticali di sporco che partono dai marcapiani e sfumano verso il basso.
	float streak_n = apollo_noise(vec2(wall_uv.x * 5.5, wall_uv.y * 0.22));
	float streak = smoothstep(0.55, 0.88, streak_n) * (1.0 - fract(floor_pos)) * plain_wall;
	c *= 1.0 - streak * 0.16 * mid_fade;
	// Macchie larghe di sporco atmosferico, più scure verso l'alto sotto le gronde.
	c *= 1.0 - smoothstep(0.55, 0.85, apollo_noise(wall_uv * vec2(0.5, 0.35) + 13.0)) * 0.07 * mid_fade;

	// Umidità di risalita: fronte irregolare, zona più scura e sale che affiora al limite.
	float front = 0.35 + apollo_noise(vec2(wall_uv.x * 1.6, 3.0)) * 0.95;
	float damp = 1.0 - smoothstep(front - 0.18, front, wall_y);
	float salt = smoothstep(front - 0.05, front, wall_y) * (1.0 - smoothstep(front, front + 0.12, wall_y));
	c *= mix(1.0, 0.76, damp * 0.65 * plain_wall);
	c = mix(c, c * 1.10 + 0.025, salt * 0.4 * plain_wall * fade);
	// Schizzi di fango e sporco da traffico nei primi centimetri.
	float splash = 1.0 - smoothstep(0.0, 0.5 + apollo_noise(vec2(wall_uv.x * 3.0, 9.0)) * 0.3, wall_y);
	c *= 1.0 - splash * 0.24;

	float chip = 0.0;
	if (close_fade > 0.01) {
		// Zone vecchie: lacune d'intonaco che lasciano vedere il laterizio, solo nella parte bassa.
		float old_zone = smoothstep(0.55, 0.78, apollo_noise(wall_uv * 0.11 + vec2(40.0, 7.0)));
		float chip_n = apollo_fbm(wall_uv * vec2(3.0, 3.6) + 7.0);
		chip = smoothstep(0.64, 0.69, chip_n) * old_zone * (1.0 - smoothstep(0.8, 2.6, wall_y)) * plain_wall * close_fade * brick_chips;
		vec3 brick_col = apollo_to_linear(vec3(0.62, 0.36, 0.28)) * (0.78 + cell_hash * 0.4);
		brick_col = mix(brick_col, apollo_to_linear(vec3(0.78, 0.72, 0.62)), joint_mask * 0.7);
		c = mix(c, brick_col, chip);
	}

#ifdef APOLLO_LIGHT
	// Solo l'effetto dei corsi di mattoni e delle lacune sul rilievo.
	float gy = (smoothstep(0.0, 0.06, f.y) - smoothstep(0.94, 1.0, f.y)) * 0.18 * masonry * fade - chip * 0.25;
	vec3 bumped = normalize(world_nrm + vec3(0.0, gy, 0.0));
#else
	float gx = (apollo_noise(wall_uv * 14.0 + vec2(0.05, 0.0)) - apollo_noise(wall_uv * 14.0 - vec2(0.05, 0.0))) * 0.12 * close_fade;
	float gy = (apollo_noise(wall_uv * 14.0 + vec2(0.0, 0.05)) - apollo_noise(wall_uv * 14.0 - vec2(0.0, 0.05))) * 0.12 * close_fade;
	// Rilievo del frattazzo, più ampio del grano fine.
	gx += (apollo_noise(wall_uv * vec2(3.4, 2.7) + vec2(0.04, 0.0) + 21.0) - apollo_noise(wall_uv * vec2(3.4, 2.7) - vec2(0.04, 0.0) + 21.0)) * 0.16 * fade;
	gy += (smoothstep(0.0, 0.06, f.y) - smoothstep(0.94, 1.0, f.y)) * 0.18 * masonry * fade;
	gy -= chip * 0.25;
	vec3 tangent_h = normalize(vec3(-world_nrm.z, 0.0, world_nrm.x));
	vec3 bumped = normalize(world_nrm + tangent_h * gx + vec3(0.0, gy, 0.0));
	bumped = normalize(bumped + (photo.normal - wall_normal) * photo_share);
#endif
	NORMAL = normalize((VIEW_MATRIX * vec4(bumped, 0.0)).xyz);

	ALBEDO = c * 0.97;
	ROUGHNESS = clamp(0.90 + photo.roughness * plain_wall - plaster * 0.06 + joint_mask * 0.08 * masonry - damp * 0.10 * plain_wall, 0.72, 0.97);
	SPECULAR = 0.22;
}
