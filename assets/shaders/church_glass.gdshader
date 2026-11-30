shader_type spatial;
#include "res://assets/shaders/noise.gdshaderinc"

uniform vec3 green_glass : source_color = vec3(0.30, 0.44, 0.38);
uniform vec3 blue_glass : source_color = vec3(0.25, 0.43, 0.55);
uniform vec3 amber_glass : source_color = vec3(0.66, 0.48, 0.27);
varying vec2 glazing;

void vertex() {
	glazing = VERTEX.zy;
}

void fragment() {
	vec2 panes = vec2(glazing.x + glazing.y * 0.48, glazing.x - glazing.y * 0.48) / 0.17;
	vec2 cell = fract(panes);
	vec2 seam = min(cell, 1.0 - cell);
	float lead = 1.0 - smoothstep(0.045, 0.045 + max(length(fwidth(panes)), 0.015), min(seam.x, seam.y));
	float tint = apollo_hash(floor(panes));
	vec3 pane = mix(blue_glass, green_glass, smoothstep(0.0, 0.55, tint));
	pane = mix(pane, amber_glass, smoothstep(0.62, 0.98, tint));
	ALBEDO = mix(pane * (0.52 + cell.y * 0.29), vec3(0.04, 0.042, 0.036), lead * 0.72);
	ROUGHNESS = 0.29;
	SPECULAR = 0.42;
}
