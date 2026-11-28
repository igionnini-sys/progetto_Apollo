shader_type spatial;
render_mode cull_disabled;
uniform vec3 panel_color : source_color = vec3(0.714, 0.839, 0.286);
// I tagli ondulati sono trasparenti: si vede davvero il piazzale dietro al pannello.
varying vec2 panel_uv;
void vertex() {
	panel_uv = VERTEX.xy + vec2(0.5);
}
void fragment() {
	float hole = 0.0;
	for (int i = 0; i < 3; i++) {
		float wave = 0.23 + float(i) * 0.27 + sin(panel_uv.y * 8.4 + float(i) * 2.1) * 0.047;
		float slot = 1.0 - smoothstep(0.034, 0.042, abs(panel_uv.x - wave));
		slot *= smoothstep(0.12, 0.16, panel_uv.y) * (1.0 - smoothstep(0.84, 0.88, panel_uv.y));
		hole = max(hole, slot);
	}
	ALPHA = 1.0 - hole;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	ALBEDO = panel_color;
	ROUGHNESS = 0.48;
	METALLIC = 0.12;
}
