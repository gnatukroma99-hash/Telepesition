shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, ambient_light_disabled, depth_draw_never, blend_add;

uniform vec4 color_a : source_color = vec4(1.0, 0.72, 0.12, 1.0);
uniform vec4 color_b : source_color = vec4(1.0, 0.38, 0.66, 1.0);
uniform vec4 color_c : source_color = vec4(1.0, 0.98, 0.88, 1.0);
uniform float progress : hint_range(0.0, 1.0) = 0.5;
uniform float fade_alpha : hint_range(0.0, 1.0) = 1.0;
uniform float intensity : hint_range(0.4, 3.0) = 1.55;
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
		// Mode 0: Premium glowing magic rune circle + inscribed geometric star
		float a_rot = ang + t * 0.9;
		float a_rev = ang - t * 1.25;
		float ring_out = exp(-pow((r - 0.91) * 32.0, 2.0));
		float ring_mid = exp(-pow((r - 0.74) * 34.0, 2.0));
		float ring_in = exp(-pow((r - 0.44) * 28.0, 2.0));
		float ticks = smoothstep(0.60, 0.92, cos(a_rot * star_points * 4.0))
			* smoothstep(0.75, 0.78, r) * (1.0 - smoothstep(0.88, 0.91, r)) * 0.85;
		float star_r = 0.52 + 0.22 * cos(a_rev * star_points);
		float star_line = exp(-pow((r - star_r) * 26.0, 2.0)) * 0.95;
		float inner_glow = (1.0 - smoothstep(0.0, 0.55, r)) * 0.32;
		val = ring_out * 1.25 + ring_mid * 0.95 + ring_in * 0.75 + ticks + star_line + inner_glow;
		hot = clamp(ring_out * 0.55 + star_line * 0.45, 0.0, 1.0);
	} else if (mode < 1.5) {
		// Mode 1: Blazing supernova sunbeam burst & radiant corona
		float rays1 = pow(0.5 + 0.5 * cos(ang * star_points + t * 2.2), 4.0);
		float rays2 = pow(0.5 + 0.5 * cos(ang * (star_points * 2.0) - t * 3.0), 6.0);
		float beam_env = (1.0 - smoothstep(0.18, 0.98, r)) * (0.45 + 0.55 * rays1 + 0.45 * rays2);
		float core = exp(-pow(r * 4.2, 2.0)) * 1.65;
		float halo = exp(-pow((r - 0.52) * 14.0, 2.0)) * 0.95;
		val = beam_env * 0.95 + core + halo;
		hot = clamp(core * 0.85 + rays2 * (1.0 - r) * 0.5, 0.0, 1.0);
	} else {
		// Mode 2: Jagged quake / infernal fissure ground ring
		float jag = sin(ang * star_points + t * 3.0) * 0.06
			+ sin(ang * (star_points * 2.3) - t * 4.5) * 0.035;
		float shock = exp(-pow((r - 0.80 + jag) * 22.0, 2.0)) * 1.35;
		float cracks = pow(0.5 + 0.5 * cos(ang * star_points + sin(r * 14.0) * 1.2), 7.0)
			* smoothstep(0.12, 0.30, r) * (1.0 - smoothstep(0.75, 0.96, r)) * 1.1;
		float center_pit = exp(-pow(r * 3.5, 2.0)) * 0.75;
		val = shock + cracks + center_pit;
		hot = clamp(shock * 0.5 + cracks * 0.65, 0.0, 1.0);
	}

	float grad_k = clamp(r * 0.85 + 0.15 * sin(ang * 2.0 + t * 2.0), 0.0, 1.0);
	vec3 col = mix(color_a.rgb, color_b.rgb, grad_k);
	col = mix(col, color_c.rgb, hot * 0.72);

	float env_fade = smoothstep(0.0, 0.08, progress) * (1.0 - smoothstep(0.78, 1.0, progress));
	float alpha = clamp(val, 0.0, 1.0) * fade_alpha * env_fade;
	if (alpha <= 0.006) {
		discard;
	}
	ALBEDO = col * intensity;
	ALPHA = alpha;
}
