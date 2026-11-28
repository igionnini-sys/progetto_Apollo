shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// Vetrate architettoniche con profondità interna, tendaggi, ombra del telaio e riflesso cielo.
#include "res://assets/shaders/noise.gdshaderinc"

varying vec2 pane;
varying float variation;

void vertex() {
	pane = VERTEX.xy + 0.5;
	variation = apollo_hash(MODEL_MATRIX[3].xz + vec2(MODEL_MATRIX[3].y * 3.7, 0.0));
}

void fragment() {
	vec3 tint = apollo_to_linear(COLOR.rgb);
	float sky = smoothstep(0.10, 0.92, pane.y);
	// Profondità stanza: soffitto in ombra in alto, parete calda al centro, pavimento scuro in basso.
	float interior_depth = smoothstep(0.15, 0.65, pane.y) * (1.0 - smoothstep(0.68, 0.96, pane.y) * 0.45);
	vec3 warm_room = mix(vec3(0.08, 0.07, 0.06), vec3(0.28, 0.23, 0.18), interior_depth * (0.45 + variation * 0.55));
	vec3 room = mix(tint * (0.24 + variation * 0.16), warm_room, 0.42);

	vec3 sky_refl = mix(tint * 0.58, tint * 1.32 + vec3(0.05, 0.07, 0.09), sky);
	float cloud = smoothstep(0.52, 0.74, apollo_noise(pane * vec2(2.2, 3.2) + variation * 11.0));
	sky_refl = mix(sky_refl, tint * 1.42 + vec3(0.07), cloud * 0.32);

	// Tende laterali con pieghe verticali morbide e veneziana opzionale in alto.
	float drape_fold = 0.85 + 0.15 * sin(pane.x * 38.0 + variation * 6.0);
	float curtain = ((1.0 - smoothstep(0.04, 0.24, pane.x)) + smoothstep(0.76, 0.96, pane.x)) * drape_fold;
	float blind = smoothstep(0.78, 0.84, pane.y) * step(0.45, fract(variation * 3.7));
	vec3 fabric = vec3(0.42, 0.39, 0.32) * (0.85 + 0.15 * pane.y);

	vec3 color = mix(room, sky_refl, 0.64 + variation * 0.20);
	color = mix(color, fabric, curtain * step(0.48, variation) * 0.58);
	color = mix(color, fabric * 0.82, blind * 0.55);

	// Ombra incassata lungo il perimetro del vetro (battuta del serramento).
	vec2 border = min(pane, 1.0 - pane);
	float inset_ao = smoothstep(0.0, 0.07, border.x) * smoothstep(0.0, 0.06, border.y);
	float top_shadow = smoothstep(0.0, 0.11, 1.0 - pane.y);
	color *= (0.68 + 0.32 * inset_ao) * (0.78 + 0.22 * top_shadow);

	ALBEDO = color;
	METALLIC = 0.24;
	ROUGHNESS = 0.11 + curtain * step(0.48, variation) * 0.12;
	SPECULAR = 0.88;
}
