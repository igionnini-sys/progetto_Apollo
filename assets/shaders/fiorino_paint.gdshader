shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// Vernice del furgoncino di Gino: rossa, lucida ma vissuta. Colore dai vertici (sporco già cotto nella mesh)
// oppure fisso, buccia d'arancia, scaglie, polvere sulle superfici orizzontali, fango e schizzi in basso,
// tetto sbiadito dal sole e striature di pioggia sulle fiancate. Come Apollo: strato trasparente lucido.
#include "res://assets/shaders/noise.gdshaderinc"

uniform vec3 base_color : source_color = vec3(0.64, 0.045, 0.03);
uniform bool use_vertex_color = true;

varying vec3 local_pos;
varying vec3 local_normal;

void vertex() {
	local_pos = VERTEX;
	local_normal = NORMAL;
}

void fragment() {
	vec3 c = use_vertex_color ? apollo_to_linear(COLOR.rgb) : base_color;
	float view_dist = length(VERTEX);
	float fine_fade = 1.0 - smoothstep(6.0, 28.0, view_dist);
	float mid_fade = 1.0 - smoothstep(25.0, 80.0, view_dist);

	// Sbiadimento: tetto e cofano, esposti al sole, schiariscono e perdono saturazione.
	float up = clamp(local_normal.y, 0.0, 1.0);
	float sun = up * smoothstep(0.9, 1.7, local_pos.y);
	float luma = dot(c, vec3(0.299, 0.587, 0.114));
	c = mix(c, mix(vec3(luma), c, 0.72) * 1.16, sun * 0.6);

	// Macchie di ritocco e sporco di fondo a bassa frequenza.
	float patches = apollo_fbm(local_pos.xz * 1.7 + local_pos.y * 2.3);
	c *= 0.93 + patches * 0.14;

	// Fango e spruzzi di strada: salgono dal fondo con bordo irregolare e striature verticali.
	float spray_h = 0.52 + (apollo_noise(vec2(local_pos.x * 3.0 + local_pos.z * 2.0, 4.0)) - 0.5) * 0.22;
	float mud = 1.0 - smoothstep(spray_h - 0.18, spray_h, local_pos.y);
	mud *= 0.55 + 0.45 * apollo_noise(vec2(local_pos.z * 9.0 + local_pos.x * 4.0, local_pos.y * 3.0));
	c = mix(c, vec3(0.20, 0.145, 0.10), mud * 0.5 * mid_fade);

	// Striature di pioggia sulle superfici verticali: sottili, sparse, a partire dalla fascia alta.
	float streak = smoothstep(0.68, 0.9, apollo_noise(vec2((local_pos.z + local_pos.x) * 11.0, local_pos.y * 0.9)));
	c *= 1.0 - streak * (1.0 - up) * 0.045 * mid_fade;

	// Polvere sulle superfici orizzontali.
	float dust = up * (0.35 + 0.65 * apollo_noise(local_pos.xz * 6.0));
	c = mix(c, vec3(0.42, 0.36, 0.30), dust * 0.12 * mid_fade);

	// Buccia d'arancia: micro-ondulazione della lamiera, visibile solo nei riflessi da vicino.
	vec3 p = local_pos * 150.0;
	float h0 = apollo_noise(p.xz + p.y * 0.7);
	float gx = apollo_noise(p.xz + p.y * 0.7 + vec2(0.7, 0.0)) - h0;
	float gz = apollo_noise(p.xz + p.y * 0.7 + vec2(0.0, 0.7)) - h0;
	NORMAL = normalize(NORMAL + vec3(gx, gz, gx - gz) * 0.014 * fine_fade);

	// Scaglie metallizzate: puntini che brillano solo a pochi metri.
	float flake = step(0.992, apollo_hash(floor(local_pos.xz * 420.0 + floor(local_pos.y * 420.0))));
	c *= 1.0 + flake * 0.35 * fine_fade;

	ALBEDO = c;
	METALLIC = flake * 0.35 * fine_fade;
	ROUGHNESS = clamp(0.2 + patches * 0.05 + mud * 0.35 + dust * 0.08 + sun * 0.06 + (h0 - 0.5) * 0.04 * fine_fade, 0.14, 0.75);
	SPECULAR = 0.5 * (1.0 - mud * 0.5);
	CLEARCOAT = 0.9 * (1.0 - mud);
	CLEARCOAT_ROUGHNESS = 0.09 + sun * 0.06;
}
