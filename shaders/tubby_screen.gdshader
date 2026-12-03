shader_type spatial;
render_mode unshaded;

// 0=classic, 1=heart, 2=wave, 3=cracked_fire, 4=aurora, 5=cracked_red, 6=galaxy
uniform int screen_style : hint_range(0, 6) = 0;
uniform vec4 accent_color : source_color = vec4(0.0, 0.898, 1.0, 1.0);
uniform bool tier_shine = false;
// The static portrait catches the sweep; live rigs advance it only while their idle runs.
uniform float shine_time = 0.58;
uniform float flash_amount : hint_range(0.0, 1.0) = 0.0;
uniform vec4 flash_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform vec4 tint_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float tint_amount : hint_range(0.0, 1.0) = 0.0;
uniform float glow_boost : hint_range(0.0, 2.0) = 0.0;
uniform float dissolve : hint_range(0.0, 1.0) = 0.0;
uniform vec4 dissolve_color : source_color = vec4(1.0, 0.88, 0.45, 1.0);
// Additive Legend3D HDR boost for bloom on High/Ultra (default 0.0 -> unchanged Tubby3D)
uniform float hdr_boost : hint_range(0.0, 2.0) = 0.0;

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

float sd_seg(vec2 p, vec2 a, vec2 b) {
	vec2 pa = p - a;
	vec2 ba = b - a;
	float h = clamp(dot(pa, ba) / max(dot(ba, ba), 0.00001), 0.0, 1.0);
	return length(pa - ba * h);
}

float sd_heart(vec2 p) {
	// Aspect-compensated plump chibi heart (UV-down space)
	vec2 q = vec2(abs(p.x * 1.42), -p.y + 0.18);
	if (q.y + q.x > 0.44) {
		return length(q - vec2(0.16, 0.30)) - 0.175;
	}
	float d1 = length(q - vec2(0.0, 0.44));
	float d2 = length(q - 0.5 * max(q.x + q.y, 0.0));
	return sqrt(min(d1 * d1, d2 * d2)) * sign(q.x - q.y);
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
	vec2 p = UV - vec2(0.5);
	vec3 col = vec3(0.72, 0.76, 0.82);

	if (screen_style == 0) {
		float pulse = 0.92 + 0.08 * sin(TIME * 2.5);
		float glow = smoothstep(0.36, 0.04, length(p) / pulse);
		col = mix(vec3(0.72, 0.76, 0.82), accent_color.rgb, glow * 0.52);
	} else if (screen_style == 1) {
		col = vec3(1.0, 0.56, 0.77);
		float pulse = 1.0 + 0.06 * sin(TIME * 3.4);
		float hd = sd_heart(p / pulse);
		col = mix(col, vec3(1.0, 0.96, 0.76), smoothstep(0.02, -0.02, hd));
	} else if (screen_style == 2) {
		col = mix(vec3(0.10, 0.26, 0.45), accent_color.rgb * 0.45, UV.y);
		float w1 = sin(UV.x * 9.0 + TIME * 3.0) * 0.12;
		float w2 = cos(UV.x * 7.0 - TIME * 2.4) * 0.10;
		col = mix(col, accent_color.rgb, smoothstep(0.08, 0.015, abs(p.y - w1)));
		col = mix(col, vec3(0.92, 0.98, 1.0), smoothstep(0.055, 0.01, abs(p.y + 0.06 - w2)));
	} else if (screen_style == 3 || screen_style == 5) {
		vec3 base_c = screen_style == 3 ? vec3(1.0, 0.42, 0.10) : vec3(0.62, 0.07, 0.20);
		vec3 hot_c = screen_style == 3 ? vec3(1.0, 0.88, 0.35) : vec3(1.0, 0.25, 0.42);
		float flicker = 0.5 + 0.5 * sin(TIME * 5.0 + UV.x * 6.0);
		col = mix(base_c, hot_c, smoothstep(0.45, 0.05, length(p)) * (0.45 + 0.25 * flicker));
		float c1 = sd_seg(p, vec2(-0.36, -0.32), vec2(0.04, 0.03));
		float c2 = sd_seg(p, vec2(0.04, 0.03), vec2(0.38, -0.22));
		float c3 = sd_seg(p, vec2(0.04, 0.03), vec2(-0.10, 0.36));
		float crack = smoothstep(0.042, 0.022, min(c1, min(c2, c3)));
		col = mix(col, vec3(0.137, 0.075, 0.220), crack);
	} else if (screen_style == 4) {
		col = mix(vec3(0.16, 0.52, 0.72), vec3(0.28, 0.90, 1.0), 1.0 - UV.y);
		float a1 = sin(UV.x * 6.5 + TIME * 2.2) * 0.14;
		float a2 = cos(UV.x * 5.5 - TIME * 1.8) * 0.12;
		col = mix(col, vec3(0.75, 0.52, 0.99), smoothstep(0.11, 0.02, abs(p.y - a1 + 0.06)));
		col = mix(col, vec3(1.0, 1.0, 1.0), smoothstep(0.065, 0.012, abs(p.y - a2)));
		col = mix(col, vec3(0.37, 0.99, 0.91), smoothstep(0.09, 0.02, abs(p.y + a1 - 0.08)));
	} else {
		col = vec3(0.043, 0.153, 0.278);
		float r = length(p);
		float ang = atan(p.y, p.x);
		float sw1 = sin(ang * 2.0 + r * 14.0 - TIME * 2.6);
		float sw2 = cos(ang * 2.0 - r * 12.0 + TIME * 2.0);
		float ring = smoothstep(0.42, 0.08, r);
		col += vec3(0.0, 0.94, 1.0) * smoothstep(0.35, 0.95, sw1) * ring * 0.75;
		col += vec3(1.0, 0.47, 0.90) * smoothstep(0.45, 0.95, sw2) * ring * 0.60;
		vec2 sg = floor(UV * vec2(10.0, 7.0));
		float rnd = fract(sin(dot(sg, vec2(12.9898, 78.233))) * 43758.5453);
		if (rnd > 0.82) {
			vec2 sc = fract(UV * vec2(10.0, 7.0)) - vec2(0.5);
			float st = smoothstep(0.22, 0.04, length(sc));
			col += vec3(1.0, 0.96, 0.88) * st * (0.5 + 0.5 * sin(TIME * 4.0 + rnd * 30.0));
		}
	}

	// Subtle CRT scanlines + diagonal glass highlight
	float scan = 0.975 + 0.025 * sin(UV.y * 90.0);
	col *= scan;
	float glass = smoothstep(0.18, 0.0, abs(UV.x + UV.y - 0.32)) * 0.14;
	col += vec3(glass);
	if (tier_shine) {
		float travel = fract(shine_time / 3.15);
		float sweep = mix(-0.98, 0.98, min(travel / 0.38, 1.0));
		float d = abs(p.x + p.y * 0.56 - sweep);
		float sheen = (1.0 - smoothstep(0.025, 0.17, d)) * 0.30;
		float polish = (1.0 - smoothstep(0.04, 0.27, abs(p.x + p.y * 0.65 + 0.45))) * 0.14;
		col = mix(col, max(col, vec3(0.95, 0.98, 1.0)), sheen + polish);
	}

	// Soft dark inner bezel vignette
	float edge = max(abs(p.x), abs(p.y));
	col = mix(col, vec3(0.137, 0.075, 0.220), smoothstep(0.45, 0.50, edge));

	col = mix(col, tint_color.rgb, tint_amount);
	col = mix(col, flash_color.rgb, flash_amount);
	float g = clamp(glow_boost, 0.0, 1.0);
	col = mix(col, col * 1.18 + accent_color.rgb * 0.28, g * 0.65);
	col = mix(col, dissolve_color.rgb * 1.6, edge_glow);
	ALBEDO = col * (1.0 + hdr_boost * 0.42);
}
