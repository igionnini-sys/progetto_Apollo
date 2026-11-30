shader_type spatial;
#include "res://assets/shaders/noise.gdshaderinc"

uniform vec3 ochre : source_color = vec3(0.91, 0.81, 0.66);
uniform vec3 salmon : source_color = vec3(0.86, 0.69, 0.58);
varying vec3 plaster_pos;

void vertex() {
	plaster_pos = VERTEX;
}

void fragment() {
	vec2 facade = plaster_pos.zy;
	float patina = apollo_fbm(facade * vec2(0.29, 0.72));
	float aggregate = apollo_noise(facade * 37.0);
	float stripe = smoothstep(0.58, 0.62, fract(facade.y / 0.72));
	float weathering = mix(0.76, 1.0, smoothstep(0.0, 3.6, facade.y));
	ALBEDO = mix(ochre, salmon, stripe) * weathering * (0.88 + patina * 0.22 + (aggregate - 0.5) * 0.055);
	ROUGHNESS = 0.87;
	SPECULAR = 0.25;
}
