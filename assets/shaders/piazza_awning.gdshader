shader_type spatial;
render_mode cull_disabled;
uniform vec3 green : source_color = vec3(0.27, 0.44, 0.34);
uniform vec3 cream : source_color = vec3(0.79, 0.81, 0.74);
varying vec2 cloth;
void vertex() { cloth = VERTEX.xy + vec2(0.5); }
void fragment() {
	float stripe = smoothstep(0.46, 0.54, fract(cloth.x * 17.0));
	float fold = 0.92 + 0.08 * cos(cloth.x * 95.0);
	ALBEDO = mix(green, cream, stripe) * fold;
	ROUGHNESS = 0.94;
	SPECULAR = 0.18;
}
