shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, ambient_light_disabled, depth_draw_never, blend_mix;

uniform vec4 color_a : source_color = vec4(0.08, 0.85, 1.0, 1.0);
uniform vec4 color_b : source_color = vec4(0.14, 0.96, 0.64, 1.0);
uniform vec4 color_c : source_color = vec4(0.70, 0.36, 1.0, 1.0);
uniform float progress : hint_range(0.0, 1.0) = 0.5;
uniform float fade_alpha : hint_range(0.0, 1.0) = 1.0;
uniform float intensity : hint_range(0.4, 2.5) = 1.15;
uniform float wave_speed : hint_range(-8.0, 8.0) = 2.6;

void fragment() {
	float t = TIME * wave_speed;
	float u = UV.x;
	float v = UV.y;

	// Silky northern-lights curtains with distinct vertical pleated folds
	float wave = sin(u * 14.0 - t + sin(u * 5.0 + t * 0.6) * 1.6);
	float fold1 = 0.5 + 0.5 * wave;
	float fold2 = 0.5 + 0.5 * sin(u * 27.0 + t * 1.25 - v * 2.4);
	float rays = pow(clamp(0.42 + 0.58 * sin(u * 48.0 - t * 1.5 + wave * 1.2), 0.0, 1.0), 1.8);
	float curtain = clamp(fold1 * 0.62 + fold2 * 0.38, 0.0, 1.0);

	// Crisp bright lower aurora hem fading smoothly up into airy vertical shafts
	float hem = exp(-pow((v - 0.14) * 7.5, 2.0));
	float v_env = smoothstep(0.0, 0.12, v) * (1.0 - smoothstep(0.32, 1.0, v));
	float h_env = smoothstep(0.0, 0.16, u) * (1.0 - smoothstep(0.84, 1.0, u));

	float sparkle = pow(
		max(0.0, sin(u * 74.0 + t * 2.2) * sin(v * 38.0 - t * 2.8)),
		12.0
	);

	// Deep iridescent 3-stop gradient (rich cyan -> aurora emerald -> celestial lilac)
	vec3 col = mix(color_a.rgb, color_b.rgb, smoothstep(0.08, 0.48, v + fold1 * 0.22));
	col = mix(col, color_c.rgb, smoothstep(0.36, 0.88, v + (1.0 - fold2) * 0.28));
	// Deepen troughs so curtain folds have jewel-like contrast instead of washing white
	col *= (0.62 + 0.52 * curtain * (0.55 + 0.45 * rays));
	col += mix(color_a.rgb, vec3(1.0), 0.42) * hem * 0.55;
	col += vec3(0.95, 1.0, 1.0) * sparkle * 0.9;

	float env_fade = smoothstep(0.0, 0.10, progress) * (1.0 - smoothstep(0.82, 1.0, progress));
	float alpha = (v_env * (0.24 + curtain * rays * 0.62) + hem * 0.52)
		* h_env * fade_alpha * env_fade;
	if (alpha <= 0.008) {
		discard;
	}
	ALBEDO = col * intensity;
	ALPHA = clamp(alpha, 0.0, 0.86);
}
