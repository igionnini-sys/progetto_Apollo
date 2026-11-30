shader_type spatial;
#include "res://assets/shaders/noise.gdshaderinc"

const int WATER = 0;
const int SPONGE = 1;
const int CLOTH = 3;

uniform int surface_kind;
uniform vec3 base_color : source_color;
uniform vec3 detail_color : source_color;
varying vec3 object_pos;
varying vec3 object_normal;

void vertex() {
	object_pos = VERTEX;
	object_normal = NORMAL;
}

void fragment() {
	ROUGHNESS = 0.93;
	SPECULAR = 0.25;
	if (surface_kind == WATER) {
		vec2 p = object_pos.xz;
		float ripple = sin(dot(p, vec2(32.0, 16.0)) + sin(p.y * 20.0) * 0.8);
		float cross_ripple = sin(dot(p, vec2(-20.0, 41.0)));
		float dapple = smoothstep(0.3, 0.77, apollo_noise(p * 8.0) * 0.8 + ripple * 0.15);
		ALBEDO = mix(base_color, detail_color, dapple);
		vec3 wave = vec3(ripple * 0.075, 1.0, cross_ripple * 0.06);
		NORMAL = normalize(mat3(VIEW_MATRIX) * mat3(MODEL_MATRIX) * wave);
		ROUGHNESS = 0.19;
		SPECULAR = 0.75;
	} else if (surface_kind == CLOTH) {
		vec2 weave = object_pos.xz * 430.0;
		float detail = (sin(weave.x) * sin(weave.y) * 0.04) * (1.0 - smoothstep(0.6, 2.3, length(fwidth(weave))));
		float hem_distance = min(UV.y, 1.0 - UV.y);
		float stitch = step(0.34, fract(UV.x * 27.0)) * smoothstep(0.015, 0.03, hem_distance) * (1.0 - smoothstep(0.052, 0.075, hem_distance));
		ALBEDO = mix(base_color, detail_color, stitch * 0.78) * (0.92 + detail + apollo_noise(object_pos.xz * 26.0) * 0.13);
	} else {
		// Proietta i pori su tutti i lati dei due strati della spugna.
		vec3 weight = abs(normalize(object_normal));
		weight /= weight.x + weight.y + weight.z;
		vec3 detail_pos = object_pos * (surface_kind == SPONGE ? 147.0 : 245.0);
		float grain = dot(weight, vec3(apollo_noise(detail_pos.yz), apollo_noise(detail_pos.xz), apollo_noise(detail_pos.xy)));
		float pores = 1.0 - smoothstep(0.13, 0.39, grain);
		ALBEDO = mix(base_color, detail_color, pores * 0.85) * (0.92 + grain * 0.15);
	}
}
