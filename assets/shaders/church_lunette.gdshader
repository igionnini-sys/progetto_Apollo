shader_type spatial;
#include "res://assets/shaders/noise.gdshaderinc"

uniform vec3 field : source_color = vec3(0.35, 0.48, 0.56);
uniform vec3 mantle : source_color = vec3(0.25, 0.39, 0.55);
uniform vec3 gilding : source_color = vec3(0.80, 0.66, 0.36);
uniform vec3 skin : source_color = vec3(0.72, 0.59, 0.44);
varying vec2 painting;

void vertex() {
	painting = VERTEX.zy - vec2(0.0, 3.60);
}

float ink(vec2 point, vec2 center, vec2 radii) {
	return 1.0 - smoothstep(0.93, 1.04, length((point - center) / radii));
}

void fragment() {
	vec2 p = painting;
	vec3 color = mix(field * 0.70, field, smoothstep(0.0, 1.3, p.y));
	color = mix(color, gilding, ink(p, vec2(0.0, 1.08), vec2(0.24, 0.24)) * 0.85);
	float robe = ink(p, vec2(0.0, 0.55), vec2(0.46, 0.57));
	color = mix(color, mantle * (0.80 + 0.19 * sin(p.x * 59.0 + p.y * 9.0)), robe);
	color = mix(color, skin, ink(p, vec2(0.0, 1.04), vec2(0.122, 0.16)));
	color = mix(color, gilding, ink(p, vec2(0.24, 0.69), vec2(0.145, 0.23)));
	color = mix(color, skin, ink(p, vec2(0.25, 0.89), vec2(0.078, 0.092)));
	float grain = 0.84 + 0.20 * apollo_noise(p * 61.0);
	ALBEDO = color * grain;
	ROUGHNESS = 0.86;
}
