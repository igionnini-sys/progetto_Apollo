shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// Fascio colorato sopra cassette e stelle della Guida libera: niente nebbia, così resta visibile anche a
// mezzo chilometro sopra i tetti. Sfuma verso l'alto e pulsa piano come il fascio della destinazione.
// Da vicino si attenua, per lasciar vedere la cassetta o la stella che contiene.
uniform vec4 tint : source_color = vec4(1.0, 0.8, 0.3, 1.0);
uniform float strength = 1.1;

varying float height;

void vertex() {
	height = VERTEX.y + 0.5;
}

void fragment() {
	float rim = 1.0 - abs(dot(NORMAL, VIEW));
	float fade = (1.0 - smoothstep(0.05, 1.0, height)) * (0.45 + rim * 0.55);
	float wave = 0.8 + 0.2 * sin(TIME * 2.0 - height * 8.0);
	float near = mix(0.18, 1.0, smoothstep(12.0, 70.0, length(VERTEX)));
	ALBEDO = tint.rgb * fade * wave * strength * near;
}
