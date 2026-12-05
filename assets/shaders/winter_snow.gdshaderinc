// Cristalli fini sopra neve compattata, proiettati in metri nel mondo.
vec3 apollo_snow_color(vec2 p, bool srgb) {
	float drift = apollo_noise(p * 1.7);
	float grains = apollo_noise(p * 15.0);
	float fine = 1.0 - smoothstep(0.012, 0.054, max(length(dFdx(p)), length(dFdy(p))));
	float crystals = (apollo_noise(p * 49.0 + 5.0) - 0.5) * fine;
	vec3 powder = vec3(0.88, 0.915, 0.95) * (0.89 + 0.12 * drift + 0.07 * grains + 0.11 * crystals);
	return srgb ? powder : apollo_to_linear(powder);
}

vec3 apollo_snow_ambient(vec3 powder, bool srgb) {
	return powder * (srgb ? vec3(0.145, 0.16, 0.18) : vec3(0.092, 0.107, 0.125));
}
