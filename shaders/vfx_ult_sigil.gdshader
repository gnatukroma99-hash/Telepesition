shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, ambient_light_disabled, depth_draw_never, blend_add;

uniform vec4 color_a : source_color = vec4(1.0, 0.72, 0.12, 1.0);
uniform vec4 color_b : source_color = vec4(1.0, 0.38, 0.66, 1.0);
uniform vec4 color_c : source_color = vec4(1.0, 0.96, 0.82, 1.0);
uniform float progress : hint_range(0.0, 1.0) = 0.5;
uniform float fade_alpha : hint_range(0.0, 1.0) = 1.0;
uniform float intensity : hint_range(0.3, 2.5) = 1.15;
uniform float mode : hint_range(0.0, 2.0) = 0.0;
uniform float star_points : hint_range(3.0, 12.0) = 6.0;

void fragment() {
	vec2 uv = UV * 2.0 - 1.0;
	float r = length(uv);
	if (r > 1.0) {
		discard;
	}
	float ang = atan(uv.y, uv.x);
	float t = TIME;
	float val = 0.0;
	float hot = 0.0;

	if (mode < 0.5) {
		// Mode 0: Precision arcane rune circle + inscribed geometric star
		float a_rot = ang + t * 0.9;
		float a_rev = ang - t * 1.25;
		float ring_out = exp(-pow((r - 0.92) * 38.0, 2.0));
		float ring_mid = exp(-pow((r - 0.75) * 40.0, 2.0));
		float ring_in = exp(-pow((r - 0.44) * 32.0, 2.0));
		float ticks = smoothstep(0.62, 0.94, cos(a_rot * star_points * 4.0))
			* smoothstep(0.76, 0.79, r) * (1.0 - smoothstep(0.89, 0.91, r)) * 0.72;
		float star_r = 0.52 + 0.22 * cos(a_rev * star_points);
		float star_line = exp(-pow((r - star_r) * 32.0, 2.0)) * 0.82;
		float inner_glow = (1.0 - smoothstep(0.0, 0.48, r)) * 0.16;
		val = ring_out * 1.0 + ring_mid * 0.78 + ring_in * 0.58 + ticks + star_line + inner_glow;
		hot = clamp(ring_out * 0.35 + star_line * 0.30, 0.0, 1.0);
	} else if (mode < 1.5) {
		// Mode 1: Crisp radial supernova sunbeam corona (saturated gold-pink, never white blob!)
		float rays1 = pow(0.5 + 0.5 * cos(ang * star_points + t * 2.0), 6.0);
		float rays2 = pow(0.5 + 0.5 * cos(ang * (star_points * 2.0) - t * 2.8), 8.0);
		float beam_env = smoothstep(0.16, 0.28, r) * (1.0 - smoothstep(0.28, 0.98, r))
			* (0.18 + 0.72 * rays1 + 0.52 * rays2);
		float core = exp(-pow(r * 5.6, 2.0)) * 0.92;
		float halo1 = exp(-pow((r - 0.46) * 20.0, 2.0)) * 0.72;
		float halo2 = exp(-pow((r - 0.74) * 26.0, 2.0)) * 0.48;
		val = beam_env + core + halo1 + halo2;
		hot = clamp(core * 0.55 + rays2 * (1.0 - r) * 0.35, 0.0, 1.0);
	} else {
		// Mode 2: Jagged infernal / seismic ground fissure ring
		float jag = sin(ang * star_points + t * 3.0) * 0.055
			+ sin(ang * (star_points * 2.3) - t * 4.5) * 0.032;
		float shock = exp(-pow((r - 0.82 + jag) * 28.0, 2.0)) * 0.98;
		float inner_r = exp(-pow((r - 0.48 - jag * 0.6) * 26.0, 2.0)) * 0.55;
		float cracks = pow(0.5 + 0.5 * cos(ang * star_points + sin(r * 14.0) * 1.1), 8.0)
			* smoothstep(0.14, 0.30, r) * (1.0 - smoothstep(0.76, 0.95, r)) * 0.85;
		val = shock + inner_r + cracks;
		hot = clamp(shock * 0.28 + cracks * 0.35, 0.0, 1.0);
	}

	float grad_k = clamp(r * 0.88 + 0.12 * sin(ang * 2.0 + t * 2.0), 0.0, 1.0);
	vec3 col = mix(color_a.rgb, color_b.rgb, grad_k);
	col = mix(col, color_c.rgb, hot * 0.45);

	float env_fade = smoothstep(0.0, 0.08, progress) * (1.0 - smoothstep(0.78, 1.0, progress));
	float alpha = clamp(val, 0.0, 0.92) * fade_alpha * env_fade;
	if (alpha <= 0.006) {
		discard;
	}
	ALBEDO = col * intensity;
	ALPHA = alpha;
}
