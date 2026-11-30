shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, ambient_light_disabled, depth_draw_never, blend_mix;

uniform vec4 color_a : source_color = vec4(0.14, 0.91, 1.0, 1.0);
uniform vec4 color_b : source_color = vec4(0.78, 0.52, 1.0, 1.0);
uniform vec4 color_c : source_color = vec4(0.95, 0.99, 1.0, 1.0);
uniform float progress : hint_range(0.0, 1.0) = 0.5;
uniform float fade_alpha : hint_range(0.0, 1.0) = 1.0;
uniform float intensity : hint_range(0.4, 2.5) = 1.25;
uniform float shatter : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec2 uv = UV * 2.0 - 1.0;
	float r = length(uv);
	if (r > 1.0) {
		discard;
	}
	float ang = atan(uv.y, uv.x);
	float t = TIME;

	float sec_id = floor((ang + 3.14159265) / 6.2831853 * 12.0);
	float shatter_gap = abs(fract((ang + 3.14159265) / 6.2831853 * 12.0) - 0.5) * 2.0;
	float radial_crack = abs(fract(r * 3.0 + sin(sec_id * 2.3) * 0.2) - 0.5) * 2.0;
	float crack_line = max(
		smoothstep(0.90, 0.99, shatter_gap),
		smoothstep(0.91, 0.99, radial_crack)
	) * smoothstep(0.05, 0.35, shatter);

	// Crisp sapphire-ice clock bezels & filigree
	float rim_outer = exp(-pow((r - 0.93) * 38.0, 2.0));
	float rim_mid = exp(-pow((r - 0.74) * 40.0, 2.0));
	float rim_inner = exp(-pow((r - 0.42) * 36.0, 2.0));
	float hub = 1.0 - smoothstep(0.05, 0.10, r);

	float h12 = abs(cos(ang * 6.0));
	float h4 = abs(cos(ang * 2.0));
	float tick_band = smoothstep(0.75, 0.78, r) * (1.0 - smoothstep(0.90, 0.92, r));
	float tick_12 = smoothstep(0.93, 0.985, h12) * tick_band;
	float tick_4 = smoothstep(0.955, 0.995, h4) * smoothstep(0.70, 0.74, r)
		* (1.0 - smoothstep(0.93, 0.96, r));
	float min_band = smoothstep(0.87, 0.89, r) * (1.0 - smoothstep(0.92, 0.935, r));
	float tick_60 = smoothstep(0.78, 0.95, abs(cos(ang * 30.0))) * min_band * 0.42;

	float f_ang = ang + t * 0.55;
	float star6 = smoothstep(0.84, 0.97, abs(cos(f_ang * 3.0)))
		* smoothstep(0.12, 0.20, r) * (1.0 - smoothstep(0.68, 0.74, r));
	float gear_ang = ang - t * 0.9;
	float gear = smoothstep(0.55, 0.90, cos(gear_ang * 12.0))
		* exp(-pow((r - 0.56) * 26.0, 2.0)) * 0.55;

	// Deep arctic sapphire dial face so bright clock hands & cyan/lilac runes POP!
	float face_mask = 1.0 - smoothstep(0.92, 0.98, r);
	vec3 ice_bg = mix(vec3(0.05, 0.14, 0.36), color_a.rgb * 0.38, r * 0.85);
	float aurora_sheen = 0.5 + 0.5 * sin(uv.x * 4.5 + uv.y * 3.0 - t * 2.2);
	ice_bg = mix(ice_bg, color_b.rgb * 0.36, aurora_sheen * 0.45);

	float line_energy = rim_outer * 1.15 + rim_mid * 0.90 + rim_inner * 0.72
		+ tick_12 * 1.05 + tick_4 * 1.25 + tick_60 + star6 * 0.58 + gear + hub * 1.15;
	vec3 line_col = mix(color_a.rgb, color_c.rgb, clamp(tick_4 * 0.65 + rim_outer * 0.4, 0.0, 1.0));
	line_col = mix(line_col, color_b.rgb, (0.5 + 0.5 * sin(ang * 3.0 + t * 1.6)) * 0.45);

	vec3 col = ice_bg + line_col * line_energy * intensity
		+ vec3(0.95, 1.0, 1.0) * crack_line * 1.8;

	float sector_drop = smoothstep(0.55, 1.0, shatter + sin(sec_id * 4.7) * 0.14);
	float alpha_raw = clamp(face_mask * 0.58 + line_energy * 0.78 + crack_line, 0.0, 1.0);
	alpha_raw *= (1.0 - sector_drop * 0.88);
	float env_fade = smoothstep(0.0, 0.08, progress) * (1.0 - smoothstep(0.86, 1.0, progress));
	float alpha = alpha_raw * fade_alpha * max(env_fade, 0.001);
	if (alpha <= 0.008) {
		discard;
	}
	ALBEDO = col;
	ALPHA = alpha;
}
