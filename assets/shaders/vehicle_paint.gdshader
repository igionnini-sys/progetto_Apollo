shader_type spatial;
render_mode cull_disabled;
#include "res://assets/shaders/noise.gdshaderinc"
uniform vec3 paint_color : source_color = vec3(0.87, 0.89, 0.87);
uniform bool wash_enabled = false;
uniform bool soap_foam = false;
uniform mat4 mesh_to_apollo;
uniform vec4 tomato_spots[13];
uniform float foam_spots[5];
uniform vec3 tomato_skin : source_color = vec3(0.46, 0.065, 0.038);
uniform vec3 tomato_juice : source_color = vec3(0.73, 0.21, 0.09);
varying vec3 local_pos;
varying vec3 body_pos;
varying vec3 body_normal;

void vertex() {
	local_pos = VERTEX;
	body_pos = (mesh_to_apollo * vec4(VERTEX, 1.0)).xyz;
	body_normal = mat3(mesh_to_apollo) * NORMAL;
}

// Scanalature, gocce e colature si leggono direttamente sulla lamiera, anche sulle curve.
float tomato_splash(vec2 offset, float seed, float aa) {
	vec2 p = offset / mix(vec2(0.39, 0.26), vec2(0.24, 0.20), fract(seed * 0.37));
	p.x += p.y * (fract(seed * 0.683) - 0.5) * 0.8;
	vec2 shape = p + (vec2(apollo_noise(p * 5.0 + seed), apollo_noise(p * 5.0 - seed)) - 0.5) * 0.31;
	float theta = atan(shape.y, shape.x + 0.00001);
	float reach = 0.59 + 0.16 * sin(theta * 3.0 + seed) + 0.12 * sin(theta * 5.0 - seed)
		+ 0.065 * sin(theta * 11.0 + seed * 3.0);
	float splash = 1.0 - smoothstep(reach - aa, reach + aa, length(shape));
	float drops = 0.0;
	for (int i = 0; i < 9; i++) {
		float id = float(i) + seed * 3.41;
		float a = id * 2.39996;
		float distance_out = 0.76 + fract(id * 0.618) * 0.60;
		vec2 center = vec2(cos(a), sin(a)) * vec2(1.12, 0.92) * distance_out;
		float size = 0.024 + fract(id * 0.731) * 0.127;
		drops = max(drops, 1.0 - smoothstep(size - aa, size + aa, length((p - center) * vec2(0.9, 1.3))));
	}
	float drip = 0.0;
	for (int i = 0; i < 3; i++) {
		float id = seed + float(i) * 1.69;
		vec2 center = vec2((fract(id * 0.549) - 0.5) * 0.8, -0.40 - fract(id * 0.327) * 0.28);
		vec2 scale = vec2(0.026 + fract(id * 0.865) * 0.053, 0.24 + fract(id * 0.734) * 0.60);
		drip = max(drip, 1.0 - smoothstep(0.64, 1.0 + aa, length((shape - center) / scale)));
	}
	return max(splash, max(drops * 0.78, drip * 0.70));
}

float foam_coverage(vec2 offset, float seed) {
	vec2 p = offset - vec2((fract(seed * 0.63) - 0.5) * 0.32, 0.16);
	float bubbles = apollo_noise(p * 35.0 + seed);
	float patches = apollo_noise(p * 10.0 - seed);
	float shape = length(p / vec2(0.34, 0.29)) + (patches - 0.5) * 0.64;
	return (1.0 - smoothstep(0.55, 1.0, shape)) * smoothstep(0.24, 0.70, bubbles * 0.54 + patches * 0.46);
}

void fragment() {
	float film = apollo_noise(local_pos.xz * 24.0 + local_pos.y * 7.0);
	float dust = (1.0 - smoothstep(0.25, 0.82, local_pos.y)) * (0.025 + 0.035 * apollo_noise(local_pos.xz * 3.0));
	ALBEDO = mix(paint_color, vec3(0.26, 0.24, 0.21), dust);
	METALLIC = 0.0;
	ROUGHNESS = 0.20 + film * 0.035 + dust;
	SPECULAR = 0.5;
	CLEARCOAT = 0.9;
	CLEARCOAT_ROUGHNESS = 0.09;
	if (wash_enabled) {
		vec3 normal = normalize(body_normal);
		float sauce = 0.0;
		float foam = 0.0;
		float aa = clamp(length(fwidth(body_pos)) * 2.1, 0.016, 0.24);
		for (int i = 0; i < 13; i++) {
			vec4 spot = tomato_spots[i];
			bool foamed = false;
			if (soap_foam && i < 5) {
				foamed = foam_spots[i] > 0.5;
			}
			if (spot.w < 0.5 && !foamed) {
				continue;
			}
			vec3 delta = body_pos - spot.xyz;
			bool side = abs(spot.x) > 0.9;
			vec2 uv = vec2(side ? delta.z : delta.x, delta.y);
			float depth = side ? abs(delta.x) : abs(delta.z);
			float facing = side ? normal.x * sign(spot.x) : normal.z * sign(spot.z);
			if (depth < 0.42 && facing > 0.14 && abs(uv.x) < 0.63 && abs(uv.y) < 0.49) {
				float projection = smoothstep(0.14, 0.67, facing) * (1.0 - smoothstep(0.25, 0.42, depth));
				if (spot.w >= 0.5) {
					sauce = max(sauce, tomato_splash(uv, float(i) + 1.0, aa) * projection);
				}
				if (foamed) {
					foam = max(foam, foam_coverage(uv, float(i) + 1.0) * projection);
				}
			}
		}
		if (sauce > 0.0) {
			vec2 surface_pos = body_pos.xy + body_pos.zy * vec2(1.31, 0.46);
			float pulp = apollo_noise(surface_pos * 17.0);
			float grain = apollo_noise(surface_pos * 126.0);
			vec3 sauce_tint = mix(tomato_skin, tomato_juice, pulp * 0.68 + (1.0 - sauce) * 0.21);
			sauce_tint *= 0.91 + grain * 0.19;
			ALBEDO = mix(ALBEDO, sauce_tint, clamp(sauce * (0.90 + grain * 0.10), 0.0, 1.0));
			ROUGHNESS = mix(ROUGHNESS, 0.31 + pulp * 0.20, sauce);
			SPECULAR = mix(SPECULAR, 0.29, sauce);
			CLEARCOAT = mix(CLEARCOAT, 0.18, sauce);
		}
		if (foam > 0.0) {
			ALBEDO = mix(ALBEDO, vec3(0.62, 0.79, 0.82), foam * 0.92);
			ROUGHNESS = mix(ROUGHNESS, 0.59, foam);
			CLEARCOAT = mix(CLEARCOAT, 0.38, foam);
		}
	}
}
