shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, ambient_light_disabled, depth_draw_never, blend_add;

uniform vec4 color_a : source_color = vec4(0.14, 0.91, 1.0, 1.0);
uniform vec4 color_b : source_color = vec4(0.20, 1.0, 0.72, 1.0);
uniform vec4 color_c : source_color = vec4(0.78, 0.48, 1.0, 1.0);
uniform float progress : hint_range(0.0, 1.0) = 0.5;
uniform float fade_alpha : hint_range(0.0, 1.0) = 1.0;
uniform float intensity : hint_range(0.4, 3.0) = 1.45;
uniform float wave_speed : hint_range(-8.0, 8.0) = 2.6;

void fragment() {
	float t = TIME * wave_speed;
	float u = UV.x;
	float v = UV.y;

	// Silky vertical northern-lights folds drifting horizontally
	float fold1 = 0.5 + 0.5 * sin(u * 16.0 - t + sin(u * 5.0 + t * 0.6) * 1.4);
	float fold2 = 0.5 + 0.5 * sin(u * 29.0 + t * 1.35 + v * 2.2);
	float curtain = pow(clamp(fold1 * 0.68 + fold2 * 0.32, 0.0, 1.0), 1.35);

	// Bright lower aurora edge fading softly upward into shimmering rays
	float bottom_glow = smoothstep(0.0, 0.16, v) * exp(-pow((v - 0.24) * 3.4, 2.0));
	float vertical_env = smoothstep(0.0, 0.14, v) * (1.0 - smoothstep(0.48, 1.0, v));
	float horiz_env = smoothstep(0.0, 0.14, u) * (1.0 - smoothstep(0.86, 1.0, u));

	// Shimmering vertical light shafts + subtle embedded sparkles
	float shafts = 0.55 + 0.45 * sin(u * 42.0 - t * 1.8) * (1.0 - v * 0.45);
	float sparkle = pow(
		max(0.0, sin(u * 68.0 + t * 2.5) * sin(v * 34.0 - t * 3.2)),
		8.0
	);

	// 3-stop iridescent aurora gradient (cyan -> emerald -> lilac)
	vec3 col = mix(color_a.rgb, color_b.rgb, smoothstep(0.12, 0.58, v + fold1 * 0.18));
	col = mix(col, color_c.rgb, smoothstep(0.45, 0.92, v + (1.0 - fold2) * 0.22));
	col += vec3(0.95, 1.0, 1.0) * (bottom_glow * 0.48 + sparkle * 0.95);

	float env_fade = smoothstep(0.0, 0.10, progress) * (1.0 - smoothstep(0.82, 1.0, progress));
	float alpha = (vertical_env * (0.28 + curtain * shafts * 0.85) + bottom_glow * 0.45)
		* horiz_env * fade_alpha * env_fade;
	if (alpha <= 0.006) {
		discard;
	}
	ALBEDO = col * intensity;
	ALPHA = clamp(alpha, 0.0, 1.0);
}
