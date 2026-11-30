shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, ambient_light_disabled, depth_draw_never, blend_mix;

uniform vec4 main_color : source_color = vec4(0.18, 0.56, 1.0, 1.0);
uniform vec4 rim_color : source_color = vec4(0.85, 0.97, 1.0, 1.0);
uniform vec4 outline_color : source_color = vec4(0.12, 0.07, 0.22, 1.0);
uniform float fresnel_power : hint_range(0.5, 6.0) = 2.2;
uniform float rim_strength : hint_range(0.0, 2.0) = 0.85;
uniform float outline_band : hint_range(0.0, 0.6) = 0.18;
uniform float scroll_speed : hint_range(-10.0, 10.0) = 3.5;
uniform float stripe_strength : hint_range(0.0, 1.0) = 0.35;
uniform float fade_alpha : hint_range(0.0, 1.0) = 0.9;
uniform float solid_mode : hint_range(0.0, 1.0) = 0.0;
uniform float vertical_fade : hint_range(0.0, 1.0) = 0.0;
uniform float crest_foam : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	float ndv = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float fres = pow(1.0 - clamp(ndv, 0.0, 1.0), fresnel_power);

	float band = sin((UV.y * 10.0 + UV.x * 6.0) - TIME * scroll_speed);
	float cel_stripe = smoothstep(0.25, 0.55, band) * stripe_strength;

	float grad = clamp(UV.y, 0.0, 1.0);
	vec3 base_col = mix(main_color.rgb * 0.72, main_color.rgb * 1.15, smoothstep(0.15, 0.85, grad));
	base_col = mix(base_col, rim_color.rgb, clamp(fres * rim_strength + cel_stripe, 0.0, 1.0));

	if (crest_foam > 0.01) {
		float foam = smoothstep(0.68, 0.88, grad + sin(UV.x * 20.0 + TIME * 4.0) * 0.06);
		base_col = mix(base_col, vec3(0.95, 0.99, 1.0), foam * crest_foam);
	}

	float edge_dark = smoothstep(1.0 - outline_band, 1.0, 1.0 - ndv) * step(0.01, outline_band);
	vec3 final_col = mix(base_col, outline_color.rgb, edge_dark * 0.78);

	float shell_alpha = mix(clamp(0.32 + fres * 0.68 + cel_stripe * 0.25, 0.0, 1.0), 1.0, solid_mode);
	float v_mask = mix(
		1.0,
		smoothstep(0.0, 0.16, grad) * smoothstep(1.0, 0.35, grad),
		vertical_fade
	);
	float alpha = shell_alpha * v_mask * fade_alpha;
	if (alpha <= 0.006) {
		discard;
	}
	ALBEDO = final_col;
	ALPHA = alpha;
}
