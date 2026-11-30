shader_type spatial;
render_mode ambient_light_disabled;

uniform vec4 albedo_color : source_color = vec4(0.486, 0.227, 0.929, 1.0);
uniform vec4 secondary_color : source_color = vec4(0.0, 0.898, 1.0, 1.0);
uniform vec4 shadow_tint : source_color = vec4(0.58, 0.50, 0.74, 1.0);
uniform float cel_threshold : hint_range(-0.5, 0.5) = 0.08;
uniform float cel_smoothness : hint_range(0.001, 0.2) = 0.04;
uniform vec4 rim_color : source_color = vec4(0.96, 0.93, 1.0, 1.0);
uniform float rim_power : hint_range(1.0, 8.0) = 3.2;
uniform float rim_strength : hint_range(0.0, 1.5) = 0.34;
uniform float flash_amount : hint_range(0.0, 1.0) = 0.0;
uniform vec4 flash_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform vec4 tint_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float tint_amount : hint_range(0.0, 1.0) = 0.0;
uniform int pattern_id : hint_range(0, 4) = 0;
uniform float emission_strength : hint_range(0.0, 3.0) = 0.0;
uniform float glow_boost : hint_range(0.0, 2.0) = 0.0;
uniform float dissolve : hint_range(0.0, 1.0) = 0.0;
uniform vec4 dissolve_color : source_color = vec4(1.0, 0.88, 0.45, 1.0);
// Additive Legend3D uniforms (all default to 0.0 -> identical Tubby3D look)
uniform float use_vcol_mask : hint_range(0.0, 1.0) = 0.0;
uniform float vcol_secondary_strength : hint_range(0.0, 1.0) = 0.0;
uniform float vcol_sparkle_strength : hint_range(0.0, 3.0) = 0.0;
uniform vec4 sparkle_color : source_color = vec4(1.0, 0.96, 0.88, 1.0);
uniform float vcol_crevice_strength : hint_range(0.0, 1.0) = 0.0;
uniform float spec_strength : hint_range(0.0, 2.0) = 0.0;
uniform float spec_size : hint_range(0.01, 0.5) = 0.065;
uniform float rim_wrap : hint_range(0.0, 1.0) = 0.0;
// matte > 0 removes environment reflections (plush fur / cloth); fuzz = soft velvet edge sheen
uniform float matte : hint_range(0.0, 1.0) = 0.0;
uniform float fuzz_strength : hint_range(0.0, 1.0) = 0.0;

varying vec3 local_pos;
varying vec3 vcol_mask;

void vertex() {
	local_pos = VERTEX;
	vcol_mask = COLOR.rgb;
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

float compute_pattern(vec3 p, int pid) {
	if (pid == 1) {
		// Soft plush belly/side patch like the 2D rig
		vec2 d = (p.xy - vec2(0.08, 0.02)) / vec2(0.16, 0.22);
		return smoothstep(1.0, 0.55, length(d)) * 0.36;
	} else if (pid == 2) {
		// Soft horizontal stripes
		float s = sin(p.y * 26.0);
		return smoothstep(0.15, 0.45, s) * 0.34;
	} else if (pid == 3) {
		// Subtle plush polka spots
		float d = sin(p.x * 22.0) * sin(p.y * 22.0) * cos(p.z * 22.0);
		return smoothstep(0.32, 0.58, d) * 0.42;
	} else if (pid == 4) {
		// Soft vertical cosmic ombre
		float g = clamp(p.y * 1.4 + 0.35, 0.0, 1.0);
		return smoothstep(0.25, 0.85, g) * 0.38;
	}
	return 0.0;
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
	float pat_mix = compute_pattern(local_pos, pattern_id);
	float vcol_on = step(0.5, use_vcol_mask);
	float r_mix = clamp(vcol_mask.r * vcol_secondary_strength * vcol_on, 0.0, 1.0);
	float comb_mix = clamp(max(pat_mix, r_mix), 0.0, 1.0);
	vec3 base = mix(albedo_color.rgb, secondary_color.rgb, comb_mix);
	float crevice = clamp(vcol_mask.b * vcol_crevice_strength * vcol_on, 0.0, 1.0);
	base = mix(base, base * shadow_tint.rgb, crevice * 0.45);
	float twinkle = 0.65 + 0.35 * sin(
		TIME * 4.2 + local_pos.x * 23.0 + local_pos.y * 31.0 + local_pos.z * 19.0
	);
	float spk = vcol_mask.g * vcol_sparkle_strength * vcol_on * twinkle;
	base = mix(base, sparkle_color.rgb, clamp(spk * 0.45, 0.0, 0.75));
	base = mix(base, tint_color.rgb, tint_amount);
	base = mix(base, flash_color.rgb, flash_amount);
	ALBEDO = mix(base, dissolve_color.rgb, edge_glow * 0.75);
	if (matte > 0.001) {
		SPECULAR = 0.5 * (1.0 - matte);
	}
	float g = clamp(glow_boost, 0.0, 1.0);
	vec3 glow_emit = mix(base, vec3(1.0, 0.96, 0.84), 0.25) * (g * 0.34);
	float base_emit = mix(0.14, 0.04, matte);
	EMISSION = base * (base_emit + emission_strength)
		+ sparkle_color.rgb * spk * 0.85
		+ glow_emit
		+ flash_color.rgb * flash_amount * 0.85
		+ dissolve_color.rgb * edge_glow * 2.2;
}

void light() {
	float vcol_on = step(0.5, use_vcol_mask);
	float crevice = clamp(vcol_mask.b * vcol_crevice_strength * vcol_on, 0.0, 1.0);
	float ndl = dot(NORMAL, LIGHT) - crevice * 0.45;
	float lit = smoothstep(
		cel_threshold - cel_smoothness,
		cel_threshold + cel_smoothness,
		ndl * ATTENUATION
	);
	vec3 lc = min(LIGHT_COLOR, vec3(1.15));
	vec3 shade = mix(shadow_tint.rgb, vec3(1.0), lit);
	DIFFUSE_LIGHT += ALBEDO * shade * lc * 0.78;
	float ndv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float g = clamp(glow_boost, 0.0, 1.0);
	float rim_lit = mix(0.25 + 0.75 * lit, 1.0, rim_wrap);
	float rim = pow(1.0 - ndv, rim_power) * (rim_strength + g * 0.45) * rim_lit;
	SPECULAR_LIGHT += rim_color.rgb * rim * lc * 0.55;
	if (fuzz_strength > 0.001) {
		// Plush velvet sheen: a broad soft edge brightening in the fur's own colour
		float fz = pow(1.0 - ndv, 1.7) * fuzz_strength * (0.3 + 0.7 * lit);
		DIFFUSE_LIGHT += mix(ALBEDO, vec3(1.0), 0.25) * lc * fz * 0.5;
	}
	if (spec_strength > 0.001) {
		vec3 half_v = normalize(LIGHT + VIEW);
		float ndh = max(dot(NORMAL, half_v), 0.0);
		float sp = smoothstep(1.0 - spec_size, 1.0 - spec_size * 0.65, ndh) * lit;
		SPECULAR_LIGHT += mix(vec3(1.0), ALBEDO, 0.30) * sp * spec_strength * lc * 0.75;
	}
}
