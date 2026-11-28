shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// Tapparella avvolgibile con stecche bombate 3D, fughe d'aerazione e terminale inferiore.
#include "res://assets/shaders/noise.gdshaderinc"

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float course = world_pos.y / 0.048;
	float f = fract(course);
	float aa = max(fwidth(course), 0.03);
	float seam = 1.0 - smoothstep(0.05, 0.05 + aa, min(f, 1.0 - f));
	float fade = 1.0 - smoothstep(0.30, 0.95, fwidth(course));
	float curve = sin(f * 3.14159265);
	vec3 base = apollo_to_linear(COLOR.rgb);
	ALBEDO = base * mix(1.0, (0.90 + curve * 0.15) * (1.0 - seam * 0.28), fade);
	NORMAL = normalize(NORMAL + vec3(0.0, cos(f * 3.14159265) * 0.22 * fade, 0.0));
	ROUGHNESS = 0.62 + seam * 0.22 * fade;
	SPECULAR = 0.34;
}
