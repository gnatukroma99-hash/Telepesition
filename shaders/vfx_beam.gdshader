shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, ambient_light_disabled, depth_draw_never, blend_add;

uniform vec4 main_color : source_color = vec4(1.0, 0.78, 0.25, 1.0);
uniform vec4 core_color : source_color = vec4(1.0, 0.96, 0.82, 1.0);
uniform float intensity : hint_range(0.2, 3.0) = 1.35;
uniform float scroll_speed : hint_range(-12.0, 12.0) = 5.5;
uniform float pulse_freq : hint_range(0.0, 30.0) = 8.0;
uniform float core_width : hint_range(0.05, 0.9) = 0.24;
uniform float edge_soft : hint_range(0.02, 0.5) = 0.34;
uniform float fade_alpha : hint_range(0.0, 1.0) = 1.0;
uniform float wipe_head : hint_range(0.0, 1.5) = 1.2;
uniform float wipe_tail : hint_range(-0.5, 1.2) = -0.2;
uniform float ribbon_mode : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	float v_dist = abs(UV.y - 0.5) * 2.0;
	float wave = sin(UV.x * 16.0 - TIME * scroll_speed) * 0.12
		+ sin(UV.x * 29.0 + TIME * scroll_speed * 1.4) * 0.06;
	float across = clamp(v_dist + wave * 0.22, 0.0, 1.0);
	float outer_mask = 1.0 - smoothstep(1.0 - edge_soft, 1.0, across);
	float core_mask = 1.0 - smoothstep(core_width * 0.4, core_width, across);

	float head_m = 1.0 - smoothstep(wipe_head - 0.16, wipe_head, UV.x);
	float tail_m = smoothstep(wipe_tail, wipe_tail + 0.18, UV.x);
	float ends = mix(1.0, smoothstep(0.0, 0.10, UV.x) * smoothstep(1.0, 0.90, UV.x), ribbon_mode);

	float energy_band = 0.84 + 0.16 * sin(UV.x * pulse_freq - TIME * scroll_speed * 1.5);
	float alpha = outer_mask * head_m * tail_m * ends * fade_alpha;
	if (alpha <= 0.005) {
		discard;
	}
	vec3 col = mix(main_color.rgb, core_color.rgb, core_mask * 0.65) * energy_band;
	ALBEDO = col * intensity;
	ALPHA = alpha;
}
