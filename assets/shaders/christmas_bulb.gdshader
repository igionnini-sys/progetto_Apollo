shader_type spatial;
#include "res://assets/shaders/noise.gdshaderinc"

varying float tip;

void vertex() {
	tip = clamp(VERTEX.y + 0.5, 0.0, 1.0);
}

void fragment() {
	vec3 tint = apollo_to_linear(COLOR.rgb);
	float rim = 1.0 - max(dot(normalize(NORMAL), normalize(VIEW)), 0.0);
	ALBEDO = tint;
	EMISSION = tint * (0.37 + tip * 1.35) * (1.0 - rim * 0.43);
	ROUGHNESS = 0.24;
	SPECULAR = 0.74;
}
