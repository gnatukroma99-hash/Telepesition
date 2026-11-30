shader_type sky;

uniform float night_mix : hint_range(0.0, 1.0) = 0.0;
uniform vec4 element_tint : source_color = vec4(0.42, 0.25, 0.90, 1.0);
uniform float element_strength : hint_range(0.0, 0.6) = 0.34;
uniform vec3 sun_dir = vec3(-0.16, 0.145, -0.975);
uniform vec3 moon_dir = vec3(0.24, 0.105, -0.965);
uniform float ult_darken : hint_range(0.0, 1.0) = 0.0;
uniform vec4 ult_color : source_color = vec4(0.18, 0.08, 0.38, 1.0);

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

void sky() {
	vec3 d = normalize(EYEDIR);
	float h = clamp(d.y, 0.0, 1.0);

	// Day gradient: vibrant anime cerulean sky with warm pastel horizon
	vec3 day_zenith = vec3(0.14, 0.50, 0.96);
	vec3 day_mid = vec3(0.32, 0.72, 0.99);
	vec3 day_hor = vec3(0.76, 0.92, 1.00);
	vec3 day_col = mix(day_hor, day_mid, smoothstep(0.0, 0.14, h));
	day_col = mix(day_col, day_zenith, smoothstep(0.10, 0.45, h));
	if (d.y < 0.0) {
		day_col = mix(day_hor, vec3(0.40, 0.72, 0.42), smoothstep(0.0, -0.25, d.y));
	}

	// Night gradient: dreamy starlit indigo-violet twilight
	vec3 night_zenith = vec3(0.05, 0.04, 0.16);
	vec3 night_mid = vec3(0.16, 0.10, 0.34);
	vec3 night_hor = vec3(0.38, 0.22, 0.56);
	vec3 night_col = mix(night_hor, night_mid, smoothstep(0.0, 0.15, h));
	night_col = mix(night_col, night_zenith, smoothstep(0.12, 0.45, h));
	if (d.y < 0.0) {
		night_col = mix(night_hor, vec3(0.08, 0.07, 0.18), smoothstep(0.0, -0.25, d.y));
	}

	vec3 col = mix(day_col, night_col, night_mix);

	// Horizon tint driven by enemy active element (25-35% along horizon band)
	float hor_band = exp(-abs(d.y) * 4.8);
	vec3 tinted_elem = mix(element_tint.rgb * 0.92 + vec3(0.12), element_tint.rgb, night_mix);
	float tint_w = hor_band * element_strength * mix(0.95, 1.12, night_mix);
	col = mix(col, tinted_elem, clamp(tint_w, 0.0, 0.52));

	// Day sun disc + warm golden halo visible above the hills
	float day_w = 1.0 - night_mix;
	if (day_w > 0.01) {
		vec3 sdir = normalize(sun_dir);
		float sdot = max(dot(d, sdir), 0.0);
		float sun_disc = smoothstep(0.9984, 0.9993, sdot);
		float sun_inner = pow(sdot, 120.0) * 0.55;
		float sun_halo = pow(sdot, 24.0) * 0.22;
		vec3 sun_glow = vec3(1.0, 0.90, 0.56) * (sun_inner + sun_halo)
			+ vec3(1.0, 0.98, 0.84) * sun_disc * 1.10;
		col += sun_glow * day_w;
	}

	// Night aurora, crisp stars, and glowing crescent moon
	if (night_mix > 0.01) {
		float az = atan(d.x, -d.z);
		float el = asin(clamp(d.y, -1.0, 1.0));

		// Soft aurora ribbon right in the upper sky band
		float wave = sin(az * 2.6 + TIME * 0.24) * 0.032 + cos(az * 5.1 - TIME * 0.16) * 0.016;
		float aurora = exp(-pow((el - 0.115 - wave) * 16.0, 2.0)) * smoothstep(0.02, 0.09, d.y);
		vec3 aurora_col = mix(vec3(0.42, 0.86, 1.0), element_tint.rgb, 0.45);
		col += aurora_col * aurora * 0.28 * night_mix;

		// Crisp twinkling stars across the night sky
		if (d.y > 0.015) {
			vec2 suv = vec2(az * 28.0, el * 28.0);
			vec2 cell = floor(suv);
			vec2 f = fract(suv);
			float r = hash21(cell);
			if (r > 0.80) {
				vec2 pos = vec2(hash21(cell + 17.3), hash21(cell + 53.7)) * 0.56 + 0.22;
				float dist = length(f - pos);
				float sz = mix(0.08, 0.14, fract(r * 29.3));
				float star = smoothstep(sz, 0.01, dist);
				float tw = 0.60 + 0.40 * sin(TIME * 2.8 + r * 80.0);
				float fade_hor = smoothstep(0.015, 0.075, d.y);
				vec3 star_col = mix(vec3(0.84, 0.92, 1.0), vec3(1.0, 0.95, 0.78), fract(r * 13.7));
				col += star_col * star * tw * fade_hor * 1.05 * night_mix;
			}
		}

		// Crescent moon + silver-lavender halo
		vec3 mdir = normalize(moon_dir);
		vec3 m_right = normalize(cross(vec3(0.0, 1.0, 0.0), mdir));
		vec3 m_up = cross(mdir, m_right);
		vec2 m_uv = vec2(dot(d, m_right), dot(d, m_up));
		float m_dist = length(m_uv);
		float m_front = step(0.0, dot(d, mdir));
		float moon_disc = smoothstep(0.042, 0.037, m_dist) * m_front;
		float moon_cut = smoothstep(0.036, 0.031, length(m_uv - vec2(0.016, 0.008))) * m_front;
		float crescent = clamp(moon_disc - moon_cut, 0.0, 1.0);
		float moon_halo = pow(max(dot(d, mdir), 0.0), 48.0) * 0.42;
		col += vec3(1.0, 0.97, 0.84) * crescent * 1.25 * night_mix;
		col += vec3(0.72, 0.80, 1.0) * moon_halo * night_mix;
	}

	if (ult_darken > 0.001) {
		float az_u = atan(d.x, -d.z);
		float band = exp(-abs(d.y - 0.08) * 6.0);
		float streaks = 0.5 + 0.5 * sin(az_u * 14.0 + TIME * 2.4);
		vec3 ult_bg = mix(ult_color.rgb * 0.22, ult_color.rgb * 0.85, band);
		ult_bg += ult_color.rgb * streaks * band * 0.28;
		col = mix(col, ult_bg, clamp(ult_darken, 0.0, 0.92));
	}

	COLOR = col;
}
