shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, ambient_light_disabled, blend_mix;

uniform vec4 color_a : source_color = vec4(1.0, 0.45, 0.08, 1.0);
uniform vec4 color_b : source_color = vec4(1.0, 0.92, 0.28, 1.0);
uniform vec4 color_c : source_color = vec4(0.14, 0.04, 0.08, 1.0);
uniform float progress : hint_range(0.0, 1.0) = 0.5;
uniform float fade_alpha : hint_range(0.0, 1.0) = 1.0;
uniform float intensity : hint_range(0.4, 3.0) = 1.25;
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
		float ribs = 0.84 + 0.16 * sin(UV.x * 62.8318);
		float flicker = 0.88 + 0.12 * sin(t * 16.0 + UV.y * 8.0);
		vec3 skin = mix(color_a.rgb * 0.72, color_a.rgb * 1.18, smoothstep(0.15, 0.85, UV.y)) * ribs;
		// Front face centred at UV.x = 0.5, UV.y = 0.52
		vec2 fp = vec2(abs(UV.x - 0.5), UV.y - 0.52);
		float eye_d = abs(fp.x - 0.095) * 1.45 + abs(fp.y - 0.095) * 1.25;
		float eye = 1.0 - smoothstep(0.045, 0.062, eye_d);
		float mouth_arch = fp.y + 0.085 - fp.x * fp.x * 1.8;
		float tooth = sin(UV.x * 95.0) * 0.016;
		float mouth = (1.0 - smoothstep(0.032, 0.048, abs(mouth_arch + tooth)))
			* (1.0 - smoothstep(0.15, 0.18, fp.x));
		float carved = clamp(eye + mouth, 0.0, 1.0);
		float stem = smoothstep(0.86, 0.92, UV.y);
		skin = mix(skin, vec3(0.28, 0.36, 0.12), stem);
		col = mix(skin, color_b.rgb * 1.75 * flicker, carved);
		col = mix(col, color_b.rgb * 1.2, fres * 0.45 * (1.0 - stem));
		float edge = smoothstep(0.70, 0.92, 1.0 - ndv);
		col = mix(col, color_c.rgb, edge * 0.78);
	} else if (style < 1.5) {
		// Style 1: Glowing cave crystal / Nu-Nu minion with crimson glitch-red scanlines
		float facet = smoothstep(0.22, 0.78, UV.y) * 0.55 + 0.45;
		vec3 base = mix(color_c.rgb, color_a.rgb * 1.15, facet);
		base = mix(base, color_a.rgb * 1.45, fres * 0.8);
		float scan = sin(UV.y * 28.0 - t * 18.0);
		float glitch_band = step(0.86, fract(sin(floor(UV.y * 14.0 + t * 9.0) * 73.1) * 43758.5));
		float red_flash = clamp(glitch_band * 0.85 + smoothstep(0.82, 0.98, scan) * 0.38, 0.0, 1.0);
		col = mix(base, color_b.rgb * 1.65, red_flash);
		float edge = smoothstep(0.74, 0.94, 1.0 - ndv);
		col = mix(col, vec3(0.06, 0.04, 0.09), edge * 0.72);
	} else if (style < 2.5) {
		// Style 2: Pitch-black cosmic void tentacle with starry violet/cyan energy veins
		float pulse = smoothstep(0.55, 0.96, sin(UV.y * 16.0 - t * 9.0));
		vec3 void_body = color_c.rgb;
		vec3 rim = mix(color_a.rgb, color_b.rgb, clamp(UV.y * 0.9 + pulse * 0.4, 0.0, 1.0));
		col = mix(void_body, rim * 1.55, clamp(fres * 1.15 + pulse * 0.32, 0.0, 1.0));
	} else {
		// Style 3: Radiant Solar-Po gold->pink wings, heart core & glossy custard drops
		float g = clamp(UV.y, 0.0, 1.0);
		float sheen = 0.5 + 0.5 * sin(UV.x * 14.0 + UV.y * 8.0 - t * 4.5);
		vec3 grad = mix(color_a.rgb, color_b.rgb, smoothstep(0.18, 0.86, g));
		float spark = pow(max(0.0, sin(UV.x * 38.0 + t * 3.0) * sin(UV.y * 32.0 - t * 2.4)), 10.0);
		col = mix(grad, color_c.rgb * 1.45, clamp(fres * 0.75 + sheen * 0.22, 0.0, 1.0));
		col += vec3(1.0, 0.98, 0.92) * spark * 1.25;
		alpha_mul = mix(0.88, 1.0, smoothstep(0.0, 0.25, ndv));
	}

	float env_fade = smoothstep(0.0, 0.08, progress) * (1.0 - smoothstep(0.82, 1.0, progress));
	float alpha = alpha_mul * fade_alpha * env_fade;
	if (alpha <= 0.008) {
		discard;
	}
	ALBEDO = col * intensity;
	ALPHA = clamp(alpha, 0.0, 1.0);
}
