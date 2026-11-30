shader_type canvas_item;

// Post-processing shader on BattleStage3D (SubViewportContainer).
// TEXTURE is the 3D SubViewport render in exact 0..1 stage UV space.
// post_level: 0 = off (low), 1 = light (medium), 2 = full (high/ultra).
uniform int post_level : hint_range(0, 2) = 2;
uniform float dim_amount : hint_range(0.0, 0.9) = 0.0;
uniform float desaturate : hint_range(0.0, 1.0) = 0.0;
uniform vec4 tint_color : source_color = vec4(0.55, 0.35, 1.0, 1.0);
uniform float tint_strength : hint_range(0.0, 0.65) = 0.0;
uniform float radial_blur : hint_range(0.0, 1.0) = 0.0;
uniform vec2 focal_point = vec2(0.5, 0.5);
uniform float chromatic : hint_range(0.0, 1.0) = 0.0;
uniform float shockwave_progress : hint_range(0.0, 1.0) = 0.0;
uniform float shockwave_strength : hint_range(0.0, 1.0) = 0.0;
uniform vec4 flash_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float flash_amount : hint_range(0.0, 1.0) = 0.0;
uniform float contrast_boost : hint_range(0.0, 0.4) = 0.0;

void fragment() {
	bool any_fx = dim_amount > 0.001
		|| desaturate > 0.001
		|| tint_strength > 0.001
		|| radial_blur > 0.001
		|| chromatic > 0.001
		|| shockwave_strength > 0.001
		|| flash_amount > 0.001
		|| contrast_boost > 0.001;

	if (!any_fx) {
		COLOR = texture(TEXTURE, UV);
	} else {
		vec2 uv = UV;
		vec2 to_center = uv - focal_point;
		float dist = length(to_center);
		vec2 dir = dist > 0.0001 ? to_center / dist : vec2(0.0);

		// Expanding impact shockwave distortion + luminous ring (post_level >= 1)
		float ring_glow = 0.0;
		if (post_level >= 1 && shockwave_strength > 0.001 && shockwave_progress > 0.001) {
			float radius = shockwave_progress * 0.92;
			float band = 0.065;
			float diff = abs(dist - radius);
			float ring = smoothstep(band, 0.0, diff) * (1.0 - shockwave_progress * 0.85);
			ring_glow = ring * shockwave_strength;
			if (post_level >= 2) {
				uv -= dir * ring * shockwave_strength * 0.012;
			}
		}

		// Edge-weighted radial zoom blur + subtle chromatic fringe (keeps target crisp!)
		vec3 col = vec3(0.0);
		float alpha = 1.0;
		float edge_mask = smoothstep(0.18, 0.72, dist);
		float blur_s = post_level == 2 ? radial_blur : (post_level == 1 ? radial_blur * 0.55 : 0.0);
		float chrom_s = post_level == 2 ? chromatic : (post_level == 1 ? chromatic * 0.55 : 0.0);

		if (blur_s > 0.002 && edge_mask > 0.002) {
			int taps = post_level >= 2 ? 6 : 4;
			float inv_taps = 1.0 / float(taps);
			float step_len = blur_s * 0.018 * edge_mask;
			vec3 acc = vec3(0.0);
			for (int i = 0; i < 6; i++) {
				if (i >= taps) {
					break;
				}
				float fi = (float(i) + 0.5) * inv_taps;
				vec2 suv = clamp(uv - dir * step_len * fi, vec2(0.001), vec2(0.999));
				if (chrom_s > 0.002) {
					vec2 coff = dir * chrom_s * 0.0045 * edge_mask;
					float r = texture(TEXTURE, clamp(suv + coff, vec2(0.001), vec2(0.999))).r;
					float g = texture(TEXTURE, suv).g;
					float b = texture(TEXTURE, clamp(suv - coff, vec2(0.001), vec2(0.999))).b;
					acc += vec3(r, g, b);
				} else {
					acc += texture(TEXTURE, suv).rgb;
				}
			}
			col = acc * inv_taps;
			alpha = texture(TEXTURE, clamp(uv, vec2(0.001), vec2(0.999))).a;
		} else if (chrom_s > 0.002 && edge_mask > 0.002) {
			vec2 coff = dir * chrom_s * 0.0045 * edge_mask;
			vec4 base_s = texture(TEXTURE, clamp(uv, vec2(0.001), vec2(0.999)));
			float r = texture(TEXTURE, clamp(uv + coff, vec2(0.001), vec2(0.999))).r;
			float b = texture(TEXTURE, clamp(uv - coff, vec2(0.001), vec2(0.999))).b;
			col = vec3(r, base_s.g, b);
			alpha = base_s.a;
		} else {
			vec4 base_s = texture(TEXTURE, clamp(uv, vec2(0.001), vec2(0.999)));
			col = base_s.rgb;
			alpha = base_s.a;
		}

		// Dramatic desaturation + cinematic contrast + element color grading
		if (desaturate > 0.001) {
			float lum = dot(col, vec3(0.299, 0.587, 0.114));
			col = mix(col, vec3(lum), desaturate);
		}
		if (contrast_boost > 0.001) {
			col = clamp((col - 0.5) * (1.0 + contrast_boost) + 0.5, vec3(0.0), vec3(1.5));
		}
		if (tint_strength > 0.001) {
			col = mix(col, col * (tint_color.rgb * 0.72 + vec3(0.32)) + tint_color.rgb * 0.12, tint_strength);
		}
		if (dim_amount > 0.001) {
			// Keep focal center slightly brighter than outer edges for anime spotlight feel
			float spot = smoothstep(0.18, 0.85, dist);
			float d_eff = dim_amount * mix(0.55, 1.0, spot);
			col *= (1.0 - d_eff);
		}

		// Luminous shockwave rim
		if (ring_glow > 0.001) {
			vec3 ring_col = mix(tint_color.rgb, vec3(1.0, 0.98, 0.94), 0.55);
			col += ring_col * ring_glow * 0.30;
		}

		// Brief crisp impact white/element flash
		if (flash_amount > 0.001) {
			col = mix(col, flash_color.rgb, clamp(flash_amount, 0.0, 0.42));
		}

		COLOR = vec4(col, alpha);
	}
}
