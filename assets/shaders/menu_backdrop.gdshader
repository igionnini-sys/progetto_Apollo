shader_type canvas_item;
// Sfondo dei menu: scena sfocata con velatura calda-ottanio e vignettatura morbida.
uniform sampler2D screen_texture : hint_screen_texture, filter_linear_mipmap;
uniform vec3 tint : source_color = vec3(0.045, 0.135, 0.185);
uniform vec3 horizon_glow : source_color = vec3(0.16, 0.24, 0.27);

void fragment() {
	float strength = COLOR.a;
	// Sotto 0,3 (pannelli laterali) la scena resta nitida.
	float blur = max(strength - 0.3, 0.0) * 5.2;
	vec3 blurred = textureLod(screen_texture, SCREEN_UV, blur).rgb;
	vec2 centered = (SCREEN_UV - 0.5) * vec2(1.15, 1.0);
	float vignette = smoothstep(0.92, 0.22, length(centered));
	vec3 backdrop_tint = mix(tint, horizon_glow, smoothstep(0.85, 0.15, SCREEN_UV.y) * 0.35);
	vec3 c = mix(blurred, backdrop_tint, strength * 0.58);
	c *= mix(1.0, 0.72 + vignette * 0.28, strength);
	COLOR = vec4(c, 1.0);
}
