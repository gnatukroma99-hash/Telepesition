shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, ambient_light_disabled, depth_draw_never, blend_mix;

uniform vec4 color_a : source_color = vec4(0.48, 0.36, 1.0, 1.0);
uniform vec4 color_b : source_color = vec4(0.0, 0.94, 1.0, 1.0);
uniform vec4 color_c : source_color = vec4(0.88, 0.40, 1.0, 1.0);
uniform float progress : hint_range(0.0, 1.0) = 0.5;
uniform float fade_alpha : hint_range(0.0, 1.0) = 1.0;
uniform float intensity : hint_range(0.4, 3.0) = 1.55;
uniform float rune_ring : hint_range(0.0, 1.0) = 1.0;
uniform float hole_radius : hint_range(0.10, 0.55) = 0.32;

float hash21(vec2 p) {
	vec2 q = fract(p * vec2(127.1, 311.7));
	q += dot(q, q + 34.53);
	return fract(q.x * q.y);
}

void fragment() {
	vec2 uv = UV * 2.0 - 1.0;
	float r = length(uv);
	if (r > 1.0) {
		discard;
	}
	float ang = atan(uv.y, uv.x);
	float t = TIME;

	// Pitch-black event horizon with razor-sharp cosmic rim
	float hole = 1.0 - smoothstep(hole_radius - 0.025, hole_radius + 0.012, r);
	float corona_ring = exp(-pow((r - hole_radius - 0.025) * 14.0, 2.0));
	float flares = 0.72 + 0.28 * sin(ang * 7.0 - t * 4.5) * sin(ang * 11.0 + t * 3.1);

	// Logarithmic galaxy accretion spiral outside the hole
	float log_r = log(max(r, 0.05));
	float sp1 = sin(ang * 3.0 - log_r * 9.5 - t * 4.2);
	float sp2 = sin(ang * 5.0 - log_r * 13.0 + t * 2.8);
	float spiral = smoothstep(-0.25, 0.92, sp1 * 0.65 + sp2 * 0.35);
	float disk_env = smoothstep(hole_radius - 0.02, hole_radius + 0.08, r)
		* (1.0 - smoothstep(0.62, 0.96, r));

	// Twinkling procedural stars inside the galaxy band
	vec2 star_cell = floor(uv * 22.0);
	float st_h = hash21(star_cell);
	vec2 st_f = fract(uv * 22.0) - 0.5;
	float st_d = length(st_f);
	float twinkle = 0.5 + 0.5 * sin(t * 7.0 + st_h * 42.0);
	float star_dot = step(0.84, st_h) * (1.0 - smoothstep(0.06, 0.24, st_d)) * twinkle * disk_env;

	// Concentric spinning cosmic rune halo (matching Astral-Winky art)
	float r_out = exp(-pow((r - 0.87) * 32.0, 2.0));
	float r_in = exp(-pow((r - 0.72) * 34.0, 2.0));
	float rune_band = smoothstep(0.73, 0.76, r) * (1.0 - smoothstep(0.84, 0.87, r));
	float r_ang = ang + t * 0.85;
	float glyph_idx = floor((r_ang + 3.14159265) / 6.2831853 * 24.0);
	float glyph_f = fract((r_ang + 3.14159265) / 6.2831853 * 24.0);
	float g_seed = hash21(vec2(glyph_idx, 3.7));
	float glyph_bar = smoothstep(0.18, 0.28, glyph_f) * (1.0 - smoothstep(0.72, 0.82, glyph_f));
	float glyph_pat = step(0.32, sin(glyph_f * 18.0 + g_seed * 12.0) * 0.5 + 0.5);
	float glyph_mid = abs(r - 0.795) < 0.032 ? 1.0 : 0.4;
	float runes = (r_out + r_in * 0.85 + rune_band * glyph_bar * glyph_pat * glyph_mid * 0.85)
		* rune_ring;

	// Colour blend: deep void -> violet -> electric cyan -> hot magenta accents
	float hue_mix = 0.5 + 0.5 * sin(ang * 2.0 + r * 5.0 - t * 1.8);
	vec3 gal_col = mix(color_a.rgb, color_b.rgb, clamp(spiral * 0.8 + hue_mix * 0.35, 0.0, 1.0));
	gal_col = mix(gal_col, color_c.rgb, smoothstep(0.55, 0.95, sp2) * 0.55);
	vec3 corona_col = mix(color_b.rgb, vec3(1.0, 0.98, 1.0), 0.55) * flares;
	vec3 rune_col = mix(color_c.rgb, color_b.rgb, 0.5 + 0.5 * sin(ang * 3.0 - t * 1.5));

	vec3 glow_rgb = gal_col * (0.35 + spiral * 0.95) * disk_env
		+ corona_col * corona_ring * 1.75
		+ rune_col * runes * 1.25
		+ vec3(0.95, 0.98, 1.0) * star_dot * 1.6;

	vec3 void_core = vec3(0.02, 0.01, 0.055);
	vec3 col = mix(glow_rgb * intensity, void_core, hole * 0.96);

	float alpha_raw = clamp(
		hole * 0.98 + corona_ring * 1.15 + disk_env * (0.28 + spiral * 0.65)
		+ runes * 0.95 + star_dot,
		0.0, 1.0
	);
	float env_fade = smoothstep(0.0, 0.08, progress) * (1.0 - smoothstep(0.84, 1.0, progress));
	float alpha = alpha_raw * fade_alpha * max(env_fade, 0.001);
	if (alpha <= 0.008) {
		discard;
	}
	ALBEDO = col;
	ALPHA = alpha;
}
