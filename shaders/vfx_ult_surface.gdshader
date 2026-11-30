shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, ambient_light_disabled, blend_mix;

uniform vec4 color_a : source_color = vec4(1.0, 0.45, 0.08, 1.0);
uniform vec4 color_b : source_color = vec4(1.0, 0.92, 0.28, 1.0);
uniform vec4 color_c : source_color = vec4(0.14, 0.04, 0.08, 1.0);
uniform float progress : hint_range(0.0, 1.0) = 0.5;
uniform float fade_alpha : hint_range(0.0, 1.0) = 1.0;
uniform float intensity : hint_range(0.4, 2.5) = 1.15;
uniform float style : hint_range(0.0, 3.0) = 0.0;

void fragment() {
	vec3 n = normalize(NORMAL);
	vec3 v = normalize(VIEW);
	float ndv = abs(dot(n, v));
	float fres = pow(1.0 - clamp(ndv, 0.0, 1.0), 2.2);
	float t = TIME;
	vec3 col = color_a.rgb;
	float alpha_mul = 1.0;

	if (style < 0.5) {
		// Style 0: Carved glowing Jack-o'-Lantern pumpkin spirit
		float ribs = 0.78 + 0.22 * sin(UV.x * 62.8318);
		float flicker = 0.88 + 0.12 * sin(t * 16.0 + UV.y * 8.0);
		vec3 skin = mix(color_a.rgb * 0.62, color_a.rgb * 1.12, smoothstep(0.15, 0.85, UV.y)) * ribs;
		// Bold carved evil face centred at UV.x = 0.5, UV.y = 0.52
		vec2 fp = vec2(abs(UV.x - 0.5), UV.y - 0.52);
		float eye_d = abs(fp.x - 0.095) * 1.25 + abs(fp.y - 0.092) * 1.12;
		float eye = 1.0 - smoothstep(0.056, 0.072, eye_d);
		float eye_rim = (1.0 - smoothstep(0.072, 0.088, eye_d)) * (1.0 - eye);
		float mouth_arch = fp.y + 0.092 - fp.x * fp.x * 2.1;
		float tooth = sin(UV.x * 84.0) * 0.020;
		float m_dist = abs(mouth_arch + tooth);
		float m_span = 1.0 - smoothstep(0.17, 0.20, fp.x);
		float mouth = (1.0 - smoothstep(0.038, 0.054, m_dist)) * m_span;
		float m_rim = (1.0 - smoothstep(0.054, 0.070, m_dist)) * m_span * (1.0 - mouth);
		float carved = clamp(eye + mouth, 0.0, 1.0);
		float dark_cut = clamp(eye_rim + m_rim, 0.0, 1.0);
		float stem = smoothstep(0.86, 0.91, UV.y);
		skin = mix(skin, vec3(0.22, 0.30, 0.09), stem);
		col = mix(skin, color_c.rgb, dark_cut * 0.85);
		col = mix(col, color_b.rgb * 1.55 * flicker, carved);
		col = mix(col, color_b.rgb * 0.95, fres * 0.35 * (1.0 - stem));
		float edge = smoothstep(0.70, 0.92, 1.0 - ndv);
		col = mix(col, color_c.rgb, edge * 0.82);
	} else if (style < 1.5) {
		// Style 1: Deep toxic-emerald cave crystal / Nu-Nu minion with sharp crimson glitch cuts
		float facet = smoothstep(0.10, 0.85, UV.y);
		float ridge = pow(abs(sin(UV.x * 15.7079)), 0.65);
		vec3 base = mix(color_c.rgb, color_a.rgb * 0.95, facet * 0.72 + ridge * 0.28);
		base = mix(base, color_a.rgb * 1.35, fres * 0.75);
		// Occasional sharp horizontal crimson glitch slices (no candy stripes!)
		float row = floor(UV.y * 16.0 + floor(t * 7.0) * 0.5);
		float rnd = fract(sin(row * 91.7 + floor(UV.x * 4.0) * 17.3) * 43758.5);
		float glitch_cut = step(0.90, rnd) * smoothstep(0.25, 0.55, UV.y);
		col = mix(base, color_b.rgb * 1.5, glitch_cut);
		float edge = smoothstep(0.68, 0.90, 1.0 - ndv);
		col = mix(col, vec3(0.04, 0.07, 0.06), edge * 0.82);
	} else if (style < 2.5) {
		// Style 2: Pitch-black cosmic void tentacle with starry violet/cyan rim glow & soft root
		float shimmer = 0.5 + 0.5 * sin(UV.y * 12.0 - t * 6.5 + UV.x * 6.283);
		float dots = pow(max(0.0, sin(UV.x * 36.0 + t * 2.0) * sin(UV.y * 44.0 - t * 4.0)), 14.0);
		vec3 void_body = color_c.rgb;
		vec3 rim = mix(color_a.rgb, color_b.rgb, clamp(UV.y * 0.85 + shimmer * 0.25, 0.0, 1.0));
		col = mix(void_body, rim * 1.32, clamp(fres * 1.15 + shimmer * 0.10, 0.0, 1.0));
		col += vec3(0.92, 0.98, 1.0) * dots * 1.3;
		alpha_mul = smoothstep(0.0, 0.12, UV.y);
	} else {
		// Style 3: Radiant Solar-Po gold->sakura-pink wings, heart core & glossy custard drops
		float g = clamp(UV.y, 0.0, 1.0);
		float sheen = 0.5 + 0.5 * sin(UV.x * 12.0 + UV.y * 7.0 - t * 4.0);
		vec3 grad = mix(color_a.rgb, color_b.rgb, smoothstep(0.15, 0.88, g));
		float spark = pow(max(0.0, sin(UV.x * 34.0 + t * 2.6) * sin(UV.y * 28.0 - t * 2.2)), 12.0);
		col = mix(grad, color_c.rgb * 1.18, clamp(fres * 0.55 + sheen * 0.16, 0.0, 1.0));
		col += vec3(1.0, 0.98, 0.90) * spark * 0.85;
		float edge = smoothstep(0.76, 0.96, 1.0 - ndv);
		col = mix(col, mix(color_b.rgb, vec3(0.55, 0.12, 0.34), 0.5), edge * 0.35);
		alpha_mul = mix(0.90, 1.0, smoothstep(0.0, 0.25, ndv));
	}

	float env_fade = smoothstep(0.0, 0.08, progress) * (1.0 - smoothstep(0.82, 1.0, progress));
	float alpha = alpha_mul * fade_alpha * env_fade;
	if (alpha <= 0.008) {
		discard;
	}
	ALBEDO = col * intensity;
	ALPHA = clamp(alpha, 0.0, 1.0);
}
