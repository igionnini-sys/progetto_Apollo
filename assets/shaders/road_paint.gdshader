shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, cull_disabled;
// Segnaletica orizzontale consumata dal traffico: vernice con ritaglio irregolare, aree scrostate,
// granuli d'asfalto affioranti e polvere. Il colore arriva dal materiale o, per le istanze, dal colore dell'istanza.
#include "res://assets/shaders/noise.gdshaderinc"

uniform vec3 paint_tint : source_color = vec3(1.0);
uniform float wear = 0.35;
uniform bool winter = false;

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = world_pos.xz;
	float dist = length(CAMERA_POSITION_WORLD - world_pos);
	float fine_fade = 1.0 - smoothstep(3.0, 11.0, dist);
	float large = apollo_fbm(p * 0.35 + 4.0);
	float medium = apollo_noise(p * 3.2);
	float fine = apollo_hash(floor(p * 55.0));
	// Zone consumate: la vernice si assottiglia e lascia affiorare granuli.
	float worn = smoothstep(0.38, 0.78, large) * wear;
	float chips = step(0.93 - worn * 0.10, fine) * fine_fade * (0.3 + worn);
	float cover = 1.0 - smoothstep(0.78, 0.95, medium * 0.6 + large * 0.5) * worn * 0.7 - chips;
	if (winter) {
		cover *= smoothstep(0.20, 0.67, large * 0.5 + medium * 0.5);
	}
	ALPHA = cover;
	ALPHA_SCISSOR_THRESHOLD = 0.45;

	vec3 paint = paint_tint * apollo_to_linear(COLOR.rgb);
	// Sporco da gomma e polvere: ingrigisce soprattutto le zone più consumate.
	float dirt = apollo_fbm(p * 1.4 + 19.0);
	paint *= 0.80 + dirt * 0.22 - worn * 0.18;
	ALBEDO = paint;
	ROUGHNESS = 0.78;
	SPECULAR = 0.3;
}
