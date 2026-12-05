shader_type spatial;
render_mode diffuse_burley, cull_disabled;
#include "res://assets/shaders/noise.gdshaderinc"

uniform bool ribbon = false;
varying vec3 local_pos;
varying vec3 local_normal;

void vertex() {
	local_pos = VERTEX;
	local_normal = NORMAL;
}

void fragment() {
	vec3 axes = abs(normalize(local_normal));
	vec2 p = axes.y > 0.6 ? local_pos.xz : vec2(axes.x > 0.6 ? local_pos.z : local_pos.x, local_pos.y);
	vec3 tint = apollo_to_linear(COLOR.rgb);
	float fine = 1.0 - smoothstep(0.006, 0.025, max(fwidth(p.x), fwidth(p.y)));
	if (ribbon) {
		float weave = sin(p.x * 610.0) * sin(p.y * 560.0);
		ALBEDO = tint * (0.95 + weave * 0.12 * fine);
		ROUGHNESS = 0.38 + weave * 0.07 * fine;
		SPECULAR = 0.61;
	} else {
		vec2 grid = vec2(p.x + p.y, p.x - p.y) * 7.0;
		vec2 q = abs(fract(grid) - 0.5);
		vec2 footprint = fwidth(grid);
		vec2 width = footprint * 0.35 + vec2(0.045, 0.072);
		float pattern_fade = 1.0 - smoothstep(0.20, 0.65, max(footprint.x, footprint.y));
		float foil = (1.0 - smoothstep(0.01, width.x, q.x)) * (1.0 - smoothstep(0.01, width.y, q.y)) * pattern_fade;
		float grain = apollo_noise(p * 160.0);
		ALBEDO = mix(tint * (0.92 + grain * 0.15 * fine), apollo_to_linear(vec3(0.88, 0.72, 0.42)), foil * 0.52);
		ROUGHNESS = mix(0.69, 0.37, foil);
		METALLIC = foil * 0.33;
		SPECULAR = 0.38;
	}
}
