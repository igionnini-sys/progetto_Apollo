shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// Persiane alla piemontese con lamelle inclinate in 3D sulle normali, telaio perimetrale e traverso.
#include "res://assets/shaders/noise.gdshaderinc"

varying vec3 world_pos;
varying vec2 local_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	local_pos = VERTEX.xy;
}

void fragment() {
	float course = world_pos.y / 0.085;
	float slat_f = fract(course);
	float aa = max(fwidth(course), 0.015);
	float groove = 1.0 - smoothstep(0.04, 0.04 + aa, min(slat_f, 1.0 - slat_f));
	float outer_frame = max(smoothstep(0.34, 0.39, abs(local_pos.x)), smoothstep(0.41, 0.45, abs(local_pos.y)));
	float mid_rail = 1.0 - smoothstep(0.025, 0.045, abs(local_pos.y + 0.03));
	float frame_mask = clamp(max(outer_frame, mid_rail), 0.0, 1.0);
	float inner_bevel = (1.0 - outer_frame) * (smoothstep(0.29, 0.34, abs(local_pos.x)) + smoothstep(0.36, 0.41, abs(local_pos.y)));
	float fade = 1.0 - smoothstep(0.28, 0.95, fwidth(course));

	vec3 color = apollo_to_linear(COLOR.rgb);
	float louver_light = mix(0.84, 1.08, slat_f) * (1.0 - groove * 0.34);
	color *= mix(louver_light, 1.03 - clamp(inner_bevel, 0.0, 1.0) * 0.14, frame_mask);
	color = mix(apollo_to_linear(COLOR.rgb), color, fade);

	float tilt = (1.0 - frame_mask) * (0.26 - groove * 0.45) * fade;
	NORMAL = normalize(NORMAL + vec3(0.0, tilt, 0.0));

	ALBEDO = color;
	ROUGHNESS = mix(0.74, 0.64, frame_mask);
	SPECULAR = 0.28;
}
