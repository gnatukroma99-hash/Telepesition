shader_type spatial;
render_mode ambient_light_disabled;

uniform vec4 skin_color : source_color = vec4(1.0, 0.91, 0.86, 1.0);
uniform vec4 eye_color : source_color = vec4(0.23, 0.51, 0.96, 1.0);
uniform vec4 outline_color : source_color = vec4(0.137, 0.075, 0.220, 1.0);
uniform vec4 blush_color : source_color = vec4(1.0, 0.45, 0.65, 0.58);
uniform vec4 mouth_color : source_color = vec4(0.84, 0.25, 0.37, 1.0);
uniform vec4 shadow_tint : source_color = vec4(0.74, 0.65, 0.84, 1.0);
uniform float cel_threshold : hint_range(-0.5, 0.5) = 0.06;
uniform float cel_smoothness : hint_range(0.001, 0.2) = 0.05;
uniform int expression : hint_range(0, 4) = 0;
uniform float blink : hint_range(0.0, 1.0) = 0.0;
uniform vec2 gaze = vec2(0.0, 0.0);
uniform float spooky : hint_range(0.0, 1.0) = 0.0;
uniform float starry : hint_range(0.0, 1.0) = 0.0;
uniform float flash_amount : hint_range(0.0, 1.0) = 0.0;
uniform vec4 flash_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform vec4 tint_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float tint_amount : hint_range(0.0, 1.0) = 0.0;
uniform float glow_boost : hint_range(0.0, 2.0) = 0.0;
uniform float dissolve : hint_range(0.0, 1.0) = 0.0;
uniform vec4 dissolve_color : source_color = vec4(1.0, 0.88, 0.45, 1.0);
// Additive Legend3D face options (all default to 0.0 -> identical Tubby3D look)
uniform float lashes : hint_range(0.0, 1.0) = 0.0;
uniform float star_pupil : hint_range(0.0, 1.0) = 0.0;
uniform float black_sclera : hint_range(0.0, 1.0) = 0.0;
uniform float fangs : hint_range(0.0, 1.0) = 0.0;
uniform float eye_glow : hint_range(0.0, 2.0) = 0.0;
uniform float third_eye : hint_range(0.0, 1.0) = 0.0;

varying vec3 local_pos;

void vertex() {
	local_pos = VERTEX;
}

float dissolve_hash(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.x + p.y) * p.z);
}

float dissolve_noise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float n000 = dissolve_hash(i);
	float n100 = dissolve_hash(i + vec3(1.0, 0.0, 0.0));
	float n010 = dissolve_hash(i + vec3(0.0, 1.0, 0.0));
	float n110 = dissolve_hash(i + vec3(1.0, 1.0, 0.0));
	float n001 = dissolve_hash(i + vec3(0.0, 0.0, 1.0));
	float n101 = dissolve_hash(i + vec3(1.0, 0.0, 1.0));
	float n011 = dissolve_hash(i + vec3(0.0, 1.0, 1.0));
	float n111 = dissolve_hash(i + vec3(1.0, 1.0, 1.0));
	float nx00 = mix(n000, n100, f.x);
	float nx10 = mix(n010, n110, f.x);
	float nx01 = mix(n001, n101, f.x);
	float nx11 = mix(n011, n111, f.x);
	return mix(mix(nx00, nx10, f.y), mix(nx01, nx11, f.y), f.z);
}

float sd_segment(vec2 p, vec2 a, vec2 b) {
	vec2 pa = p - a;
	vec2 ba = b - a;
	float h = clamp(dot(pa, ba) / max(dot(ba, ba), 0.00001), 0.0, 1.0);
	return length(pa - ba * h);
}

float sd_arc_upper(vec2 p, float r) {
	if (p.y > 0.0) {
		return min(length(p - vec2(-r, 0.0)), length(p - vec2(r, 0.0)));
	}
	return abs(length(p) - r);
}

float sd_arc_lower(vec2 p, float r, float half_x) {
	if (p.y < 0.0 || abs(p.x) > half_x) {
		float ey = sqrt(max(r * r - half_x * half_x, 0.0));
		return min(length(p - vec2(-half_x, ey)), length(p - vec2(half_x, ey)));
	}
	return abs(length(p) - r);
}

float sd_star4(vec2 p, float r) {
	vec2 ap = abs(p) / max(r, 0.0001);
	return pow(ap.x, 0.56) + pow(ap.y, 0.56);
}

float sd_triangle(vec2 p, vec2 a, vec2 b, vec2 c) {
	vec2 e0 = b - a;
	vec2 e1 = c - b;
	vec2 e2 = a - c;
	vec2 v0 = p - a;
	vec2 v1 = p - b;
	vec2 v2 = p - c;
	vec2 pq0 = v0 - e0 * clamp(dot(v0, e0) / max(dot(e0, e0), 0.00001), 0.0, 1.0);
	vec2 pq1 = v1 - e1 * clamp(dot(v1, e1) / max(dot(e1, e1), 0.00001), 0.0, 1.0);
	vec2 pq2 = v2 - e2 * clamp(dot(v2, e2) / max(dot(e2, e2), 0.00001), 0.0, 1.0);
	float s = sign(e0.x * e2.y - e0.y * e2.x);
	vec2 d = min(
		min(
			vec2(dot(pq0, pq0), s * (v0.x * e0.y - v0.y * e0.x)),
			vec2(dot(pq1, pq1), s * (v1.x * e1.y - v1.y * e1.x))
		),
		vec2(dot(pq2, pq2), s * (v2.x * e2.y - v2.y * e2.x))
	);
	return -sqrt(d.x) * sign(d.y);
}

vec3 draw_single_eye(vec2 uv, vec2 center, float side_sgn, vec3 col, inout float glow_mask) {
	vec2 p = uv - center;
	float aa = 0.007;
	float out_x = -side_sgn;

	// Subtle expressive anime eyebrow above the eye for legends (lashes > 0.5)
	if (lashes > 0.5) {
		float tilt = fangs > 0.5 ? 0.022 : -0.010;
		vec2 ba = vec2(out_x * 0.072, -0.205 - tilt);
		vec2 bb = vec2(-out_x * 0.056, -0.205 + tilt);
		float d_brow = sd_segment(p, ba, bb);
		float brow_m = smoothstep(0.015 + aa, 0.015 - aa, d_brow);
		col = mix(col, outline_color.rgb, brow_m * 0.90);
	}

	// Expression 2: hurt (> <)
	if (expression == 2) {
		float d1 = sd_segment(p, vec2(-0.075 * side_sgn, -0.058), vec2(0.068 * side_sgn, 0.0));
		float d2 = sd_segment(p, vec2(0.068 * side_sgn, 0.0), vec2(-0.075 * side_sgn, 0.058));
		float stroke = smoothstep(0.024 + aa, 0.024 - aa, min(d1, d2));
		return mix(col, outline_color.rgb, stroke);
	}

	// Expression 3: KO (X X)
	if (expression == 3) {
		float d1 = sd_segment(p, vec2(-0.068, -0.068), vec2(0.068, 0.068));
		float d2 = sd_segment(p, vec2(0.068, -0.068), vec2(-0.068, 0.068));
		float stroke = smoothstep(0.024 + aa, 0.024 - aa, min(d1, d2));
		return mix(col, outline_color.rgb, stroke);
	}

	// Expression 4: soft downward closed lids, distinct from happy and KO.
	if (expression == 4) {
		float d_lid = sd_arc_lower(p + vec2(0.0, 0.057), 0.097, 0.084);
		return mix(col, outline_color.rgb, smoothstep(0.024 + aa, 0.024 - aa, d_lid));
	}

	// Expression 1: happy OR closed blink (^ ^)
	if (expression == 1 || blink > 0.72) {
		float d_arc = sd_arc_upper(p - vec2(0.0, 0.032), 0.082);
		float stroke = smoothstep(0.024 + aa, 0.024 - aa, d_arc);
		if (lashes > 0.5) {
			float d_w = sd_segment(p, vec2(out_x * 0.074, 0.015), vec2(out_x * 0.125, -0.018));
			stroke = max(stroke, smoothstep(0.016 + aa, 0.016 - aa, d_w));
		}
		return mix(col, outline_color.rgb, stroke);
	}

	// Normal anime eye with vertical blink squeeze
	float open_y = max(1.0 - blink * 0.92, 0.12);
	vec2 rad = vec2(0.116, 0.150 * open_y);
	vec2 q = p / rad;
	float dist = length(q);

	// Winged anime eyelashes (drawn before eye interior so rim blends seamlessly)
	if (lashes > 0.5) {
		float d_wing1 = sd_segment(
			p,
			vec2(out_x * 0.085, -0.068 * open_y),
			vec2(out_x * 0.165, -0.105 * open_y)
		);
		float d_wing2 = sd_segment(
			p,
			vec2(out_x * 0.098, -0.022 * open_y),
			vec2(out_x * 0.152, -0.048 * open_y)
		);
		float d_lid = sd_arc_upper(p - vec2(0.0, 0.012 * open_y), 0.126);
		float lid_m = smoothstep(0.022 + aa, 0.022 - aa, d_lid) * step(p.y, 0.02);
		float wing_m = max(
			smoothstep(0.018 + aa, 0.012 - aa, d_wing1),
			smoothstep(0.013 + aa, 0.008 - aa, d_wing2)
		);
		col = mix(col, outline_color.rgb, max(lid_m, wing_m));
	}

	// Outer dark rim
	float outer_mask = smoothstep(1.16, 1.06, dist);
	if (outer_mask <= 0.001) {
		return col;
	}

	vec2 g_off = clamp(gaze, vec2(-1.0), vec2(1.0)) * vec2(0.030, 0.026 * open_y);
	vec3 eye_px = outline_color.rgb;
	float inner_mask = smoothstep(1.0, 0.90, dist);
	float local_glow = 0.0;

	if (black_sclera > 0.5) {
		vec3 base_blk = vec3(0.032, 0.016, 0.058);
		vec3 c_eye = base_blk;
		if (star_pupil > 0.5) {
			// Astral-style luminous 4-point star pupil inside velvet-black sclera
			vec2 sp = (p - g_off) * vec2(1.0, 1.0 / max(open_y, 0.12));
			float sr = sd_star4(sp, 0.088);
			float s_halo = smoothstep(1.45, 0.58, sr);
			float s_body = smoothstep(1.02, 0.76, sr);
			float s_core = smoothstep(0.62, 0.34, sr);
			c_eye = mix(c_eye, eye_color.rgb * 0.85, s_halo * 0.65);
			c_eye = mix(c_eye, mix(eye_color.rgb, vec3(1.0), 0.25), s_body);
			c_eye = mix(c_eye, vec3(1.0), s_core);
			vec2 dot_p = p - g_off * 0.6 - vec2(-0.046, -0.052 * open_y);
			float dot_m = smoothstep(1.05, 0.55, length(dot_p / vec2(0.020, 0.022 * open_y)));
			c_eye = mix(c_eye, vec3(1.0), dot_m);
			local_glow = max(s_body, s_halo * 0.7);
		} else {
			// Inferno / Cave intense glowing iris inside black sclera
			float iris_d = length((p - g_off) / vec2(0.068, 0.082 * open_y));
			float iris_m = smoothstep(1.05, 0.80, iris_d);
			vec3 iris_c = mix(eye_color.rgb * 0.65, mix(eye_color.rgb, vec3(1.0, 0.92, 0.95), 0.28),
				clamp((p.y - g_off.y) / (0.09 * open_y) * 0.5 + 0.5, 0.0, 1.0));
			c_eye = mix(c_eye, iris_c, iris_m);
			float pup_d = length((p - g_off) / vec2(0.024, 0.048 * open_y));
			c_eye = mix(c_eye, vec3(0.05, 0.015, 0.06), smoothstep(1.05, 0.75, pup_d));
			float hi = length((p - g_off - vec2(-0.026, -0.038 * open_y)) / vec2(0.024, 0.026 * open_y));
			c_eye = mix(c_eye, vec3(1.0), smoothstep(1.05, 0.60, hi));
			local_glow = iris_m;
		}
		eye_px = mix(eye_px, c_eye, inner_mask);
	} else if (spooky > 0.5) {
		vec3 base_spooky = vec3(0.078, 0.043, 0.125);
		float core_d = length((p - g_off) / vec2(0.052, 0.060 * open_y));
		float core_m = smoothstep(1.05, 0.78, core_d);
		vec3 c_eye = mix(base_spooky, eye_color.rgb, core_m);
		float hi = length((p - g_off - vec2(-0.028, -0.040 * open_y)) / vec2(0.026, 0.028 * open_y));
		c_eye = mix(c_eye, vec3(1.0), smoothstep(1.05, 0.65, hi));
		eye_px = mix(eye_px, c_eye, inner_mask);
		local_glow = core_m;
	} else {
		float grad_y = clamp(q.y * 0.5 + 0.5, 0.0, 1.0);
		vec3 top_iris = eye_color.rgb * 0.56;
		vec3 bot_iris = mix(eye_color.rgb, vec3(1.0, 0.98, 1.0), 0.36);
		vec3 c_eye = mix(top_iris, bot_iris, smoothstep(0.15, 0.88, grad_y));

		float pup_d = length((p - g_off - vec2(0.0, 0.016 * open_y)) / vec2(0.055, 0.068 * open_y));
		c_eye = mix(c_eye, vec3(0.10, 0.047, 0.14), smoothstep(1.02, 0.82, pup_d));

		if (star_pupil > 0.5) {
			// Solar / Cryo luminous 4-point anime star inside the iris
			vec2 sp = (p - g_off - vec2(0.0, 0.012 * open_y)) * vec2(1.0, 1.0 / max(open_y, 0.12));
			float sr = sd_star4(sp, 0.068);
			float s_body = smoothstep(1.02, 0.72, sr);
			float s_core = smoothstep(0.62, 0.32, sr);
			c_eye = mix(c_eye, mix(eye_color.rgb, vec3(1.0, 0.98, 0.88), 0.65), s_body * 0.95);
			c_eye = mix(c_eye, vec3(1.0), s_core);
			local_glow = max(inner_mask * 0.48, s_body * 1.05);
		} else {
			local_glow = inner_mask * 0.52;
		}

		float hi1_r = mix(0.036, 0.043, starry);
		vec2 hi1_p = p - g_off * 0.5 - vec2(-0.040, -0.052 * open_y);
		float hi1 = length(hi1_p / vec2(hi1_r, hi1_r * open_y));
		c_eye = mix(c_eye, vec3(1.0), smoothstep(1.05, 0.65, hi1));

		vec2 hi2_p = p - g_off * 0.4 - vec2(0.038, 0.044 * open_y);
		float hi2 = length(hi2_p / vec2(0.021, 0.023 * open_y));
		c_eye = mix(c_eye, vec3(1.0), smoothstep(1.08, 0.62, hi2));

		if (starry > 0.5) {
			vec2 sp = p - g_off - vec2(0.026, -0.028 * open_y);
			float star_d = min(abs(sp.x) + abs(sp.y) * 3.5, abs(sp.y) + abs(sp.x) * 3.5);
			c_eye = mix(c_eye, vec3(1.0, 0.98, 0.85), smoothstep(0.036, 0.016, star_d) * 0.88);
		}
		eye_px = mix(eye_px, c_eye, inner_mask);
	}

	glow_mask = max(glow_mask, local_glow * inner_mask * outer_mask);
	return mix(col, eye_px, outer_mask);
}

vec3 draw_third_eye(vec2 uv, vec3 col, inout float glow_mask) {
	vec2 p = uv - vec2(0.50, 0.215);
	float aa = 0.006;
	float open_y = expression == 3 ? 0.14 : max(1.0 - blink * 0.88, 0.14);
	vec2 ps = vec2(p.x, p.y / open_y);
	// Almond eye SDF from two intersecting circles
	float d_almond = max(
		length(ps - vec2(0.0, 0.046)) - 0.092,
		length(ps - vec2(0.0, -0.046)) - 0.092
	);
	float outer_m = smoothstep(0.015 + aa, 0.015 - aa, d_almond);
	float inner_m = smoothstep(aa, -aa, d_almond);

	vec3 t_col = outline_color.rgb;
	vec3 inner_c = mix(eye_color.rgb * 0.48, eye_color.rgb, 0.65);
	float iris_d = length(ps / vec2(0.038, 0.038));
	inner_c = mix(inner_c, mix(eye_color.rgb, vec3(1.0), 0.55), smoothstep(1.05, 0.62, iris_d));
	float pup_d = length(ps / vec2(0.016, 0.024));
	inner_c = mix(inner_c, outline_color.rgb, smoothstep(1.05, 0.65, pup_d));
	float hi_d = length((ps - vec2(-0.014, -0.012)) / vec2(0.012, 0.012));
	inner_c = mix(inner_c, vec3(1.0), smoothstep(1.05, 0.55, hi_d));
	t_col = mix(t_col, inner_c, inner_m);
	col = mix(col, t_col, outer_m);

	// Delicate vertical accent dots above and below the third eye
	float dot_top = smoothstep(0.015, 0.008, length(p - vec2(0.0, -0.070)));
	float dot_bot = smoothstep(0.013, 0.007, length(p - vec2(0.0, 0.070)));
	col = mix(col, eye_color.rgb, max(dot_top, dot_bot) * 0.92);

	glow_mask = max(glow_mask, inner_m * 0.72);
	return col;
}

void fragment() {
	float edge_glow = 0.0;
	if (dissolve > 0.001) {
		if (dissolve >= 0.999) {
			discard;
		}
		float dn = dissolve_noise(local_pos * 8.0) * 0.72 + dissolve_noise(local_pos * 16.0) * 0.28;
		float cut = dissolve * 1.14 - 0.14;
		if (dn < cut) {
			discard;
		}
		edge_glow = 1.0 - smoothstep(0.0, 0.14, dn - cut);
	}
	vec3 col = skin_color.rgb;
	float aa = 0.008;
	float eye_glow_mask = 0.0;

	// Soft anime cheek blush
	float blush_boost = expression == 1 ? 1.3 : 1.0;
	float b_l = length((UV - vec2(0.18, 0.65)) / vec2(0.105, 0.052));
	float b_r = length((UV - vec2(0.82, 0.65)) / vec2(0.105, 0.052));
	float blush_m = max(smoothstep(1.0, 0.22, b_l), smoothstep(1.0, 0.22, b_r));
	col = mix(col, blush_color.rgb, clamp(blush_m * blush_color.a * blush_boost, 0.0, 0.85));

	// Both eyes
	col = draw_single_eye(UV, vec2(0.30, 0.46), 1.0, col, eye_glow_mask);
	col = draw_single_eye(UV, vec2(0.70, 0.46), -1.0, col, eye_glow_mask);

	// Forehead third eye (Cryo-Walten)
	if (third_eye > 0.5) {
		col = draw_third_eye(UV, col, eye_glow_mask);
	}

	// Mouth
	vec2 mp = UV - vec2(0.50, 0.69);
	if (expression == 1) {
		// Happy open D-shaped rosy smile with clean outline
		vec2 hp = mp - vec2(0.0, -0.018);
		float r_m = 0.072;
		float d_fill = max(-hp.y, length(hp) - r_m);
		col = mix(col, mouth_color.rgb, smoothstep(aa, -aa, d_fill));
		if (fangs > 0.5) {
			float f1 = sd_triangle(hp, vec2(-0.048, 0.0), vec2(-0.022, 0.0), vec2(-0.036, 0.034));
			float f2 = sd_triangle(hp, vec2(0.022, 0.0), vec2(0.048, 0.0), vec2(0.036, 0.034));
			col = mix(col, vec3(1.0), smoothstep(0.004, -0.004, min(f1, f2)));
		}
		float d_top = sd_segment(hp, vec2(-r_m, 0.0), vec2(r_m, 0.0));
		float d_bot = sd_arc_lower(hp, r_m, r_m);
		col = mix(col, outline_color.rgb, smoothstep(0.013 + aa, 0.013 - aa, min(d_top, d_bot)));
	} else if (expression == 2) {
		// Hurt small O mouth
		float d_o = length(mp / vec2(0.048, 0.056));
		col = mix(col, mouth_color.rgb, smoothstep(1.06, 0.82, d_o));
		col = mix(col, outline_color.rgb, smoothstep(0.18, 0.06, abs(d_o - 1.0)));
	} else if (expression == 3) {
		// KO wavy dizzy mouth
		float wave_y = sin(mp.x * 52.0) * 0.015;
		float d_w = abs(mp.y - wave_y);
		float mask_x = smoothstep(0.088, 0.070, abs(mp.x));
		col = mix(col, outline_color.rgb, smoothstep(0.015 + aa, 0.015 - aa, d_w) * mask_x);
	} else if (expression == 4) {
		float d_sleep = length(mp / vec2(0.026, 0.036));
		col = mix(col, outline_color.rgb, smoothstep(1.23, 0.78, d_sleep));
	} else if (fangs > 0.5) {
		// Mischievous anime fang smirk (Inferno-Po / Cave-Dipsy)
		vec2 sp = mp - vec2(0.0, -0.036);
		float d_s = sd_arc_lower(sp, 0.088, 0.076);
		float f1 = sd_triangle(mp, vec2(-0.062, 0.022), vec2(-0.028, 0.034), vec2(-0.048, 0.072));
		float f2 = sd_triangle(mp, vec2(0.028, 0.034), vec2(0.062, 0.022), vec2(0.048, 0.072));
		float fang_d = min(f1, f2);
		col = mix(col, outline_color.rgb, smoothstep(0.008 + aa, 0.004 - aa, fang_d));
		col = mix(col, vec3(1.0, 0.99, 1.0), smoothstep(0.004, -0.003, fang_d));
		col = mix(col, outline_color.rgb, smoothstep(0.014 + aa, 0.014 - aa, d_s));
	} else {
		// Cute gentle smile arc
		float d_s = sd_arc_lower(mp - vec2(0.0, -0.025), 0.060, 0.050);
		col = mix(col, outline_color.rgb, smoothstep(0.015 + aa, 0.015 - aa, d_s));
	}

	float eg = clamp(eye_glow, 0.0, 2.0) * eye_glow_mask;
	vec3 glow_tint = mix(eye_color.rgb, vec3(1.0), clamp(eye_glow_mask - 0.65, 0.0, 0.55));
	col = mix(col, glow_tint, clamp(eg * 0.35, 0.0, 0.65));
	col = mix(col, tint_color.rgb, tint_amount);
	col = mix(col, flash_color.rgb, flash_amount);
	ALBEDO = mix(col, dissolve_color.rgb, edge_glow * 0.75);
	float g = clamp(glow_boost, 0.0, 1.0);
	vec3 glow_emit = mix(col, vec3(1.0, 0.96, 0.88), 0.20) * (g * 0.24);
	vec3 eye_emit = glow_tint * (eg * 1.65);
	EMISSION = col * 0.16
		+ eye_emit
		+ glow_emit
		+ flash_color.rgb * flash_amount * 0.85
		+ dissolve_color.rgb * edge_glow * 2.2;
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	float lit = smoothstep(
		cel_threshold - cel_smoothness,
		cel_threshold + cel_smoothness,
		ndl * ATTENUATION
	);
	vec3 lc = min(LIGHT_COLOR, vec3(1.15));
	vec3 shade = mix(shadow_tint.rgb, vec3(1.0), lit);
	DIFFUSE_LIGHT += ALBEDO * shade * lc * 0.78;
}
