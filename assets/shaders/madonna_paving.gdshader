shader_type spatial;
#include "res://assets/shaders/noise.gdshaderinc"
uniform vec3 base_color : source_color = vec3(0.67, 0.57, 0.45);
varying vec3 world_pos;
void vertex() { world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 uv = vec2(dot(world_pos.xz, vec2(0.942, 0.336)), dot(world_pos.xz, vec2(-0.336, 0.942)));
	vec2 p = uv / vec2(0.20, 0.10);
	p.x += mod(floor(p.y), 2.0) * 0.5;
	vec2 edge = min(fract(p), 1.0 - fract(p));
	vec2 aa = max(fwidth(p), vec2(0.025));
	float joint = 1.0 - smoothstep(0.025, aa.x + 0.025, edge.x) * smoothstep(0.045, aa.y + 0.045, edge.y);
	float fade = 1.0 - smoothstep(15.0, 65.0, length(CAMERA_POSITION_WORLD - world_pos));
	vec2 band = abs(fract(uv / 5.2 + 0.5) - 0.5);
	float stripe = 1.0 - smoothstep(0.016, 0.026, min(band.x, band.y));
	vec3 stone = base_color * (0.93 + 0.12 * apollo_hash(floor(p)));
	stone = mix(stone, base_color * 1.22, stripe * 0.65);
	ALBEDO = stone * (1.0 - joint * 0.25 * fade);
	ROUGHNESS = 0.90;
	SPECULAR = 0.24;
}
