shader_type spatial;
render_mode ambient_light_disabled;

// Premium anime cel-shaded hair shader for Supreme Legends:
// - 2-tone cel lighting with ATTENUATION (receives sun shadows)
// - Col vertex-color masks: R = ombre 2nd colour, G = star sparkle, B = crevice shadow
// - View-dependent anime "angel ring" anisotropic specular highlight band with strand serration
// - Full Tubby3D/Legend3D status compatibility (dissolve, flash, tint, glow_boost)

uniform vec4 albedo_color : source_color = vec4(0.49, 0.36, 1.0, 1.0);
uniform vec4 secondary_color : source_color = vec4(0.35, 0.92, 1.0, 1.0);
uniform vec4 shadow_tint : source_color = vec4(0.50, 0.42, 0.72, 1.0);
uniform float cel_threshold : hint_range(-0.5, 0.5) = 0.06;
uniform float cel_smoothness : hint_range(0.001, 0.2) = 0.055;

uniform vec4 ring_color : source_color = vec4(1.0, 0.97, 1.0, 1.0);
uniform float ring_strength : hint_range(0.0, 2.0) = 0.74;
uniform float ring_width : hint_range(0.02, 0.45) = 0.105;
uniform float ring_shift : hint_range(-0.6, 0.6) = 0.16;
uniform float strand_freq : hint_range(4.0, 48.0) = 16.0;

uniform vec4 rim_color : source_color = vec4(0.95, 0.94, 1.0, 1.0);
uniform float rim_power : hint_range(1.0, 8.0) = 3.0;
uniform float rim_strength : hint_range(0.0, 1.5) = 0.42;

uniform float use_vcol_mask : hint_range(0.0, 1.0) = 0.0;
uniform float vcol_secondary_strength : hint_range(0.0, 1.0) = 0.92;
uniform float vcol_sparkle_strength : hint_range(0.0, 3.0) = 0.55;
uniform vec4 sparkle_color : source_color = vec4(1.0, 0.97, 0.90, 1.0);
uniform float vcol_crevice_strength : hint_range(0.0, 1.0) = 0.65;

uniform float flash_amount : hint_range(0.0, 1.0) = 0.0;
uniform vec4 flash_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform vec4 tint_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float tint_amount : hint_range(0.0, 1.0) = 0.0;
uniform float emission_strength : hint_range(0.0, 3.0) = 0.0;
uniform float glow_boost : hint_range(0.0, 2.0) = 0.0;
uniform float dissolve : hint_range(0.0, 1.0) = 0.0;
uniform vec4 dissolve_color : source_color = vec4(1.0, 0.88, 0.45, 1.0);

varying vec3 local_pos;
varying vec3 vcol_mask;
varying vec3 v_up_dir;

void vertex() {
	local_pos = VERTEX;
	vcol_mask = COLOR.rgb;
	v_up_dir = normalize((MODELVIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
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

	float vcol_on = step(0.5, use_vcol_mask);
	float r_mix = clamp(vcol_mask.r * vcol_secondary_strength * vcol_on, 0.0, 1.0);
	// Subtle vertical fallback ombre when no vertex colour mask is present
	float auto_grad = clamp((1.15 - local_pos.y) * 0.65, 0.0, 1.0) * (1.0 - vcol_on) * 0.45;
	float omb = clamp(max(r_mix, auto_grad), 0.0, 1.0);
	vec3 base = mix(albedo_color.rgb, secondary_color.rgb, omb);

	// Subtle glossy strand tint variation
	float ang = atan(local_pos.x, local_pos.z);
	float strand_var = sin(ang * strand_freq + local_pos.y * 5.0) * 0.5 + 0.5;
	base *= mix(0.95, 1.05, strand_var);

	float crevice = clamp(vcol_mask.b * vcol_crevice_strength * vcol_on, 0.0, 1.0);
	base = mix(base, base * shadow_tint.rgb, crevice * 0.50);

	float twinkle = 0.65 + 0.35 * sin(
		TIME * 4.5 + local_pos.x * 27.0 + local_pos.y * 33.0 + local_pos.z * 21.0
	);
	float spk = vcol_mask.g * vcol_sparkle_strength * vcol_on * twinkle;
	base = mix(base, sparkle_color.rgb, clamp(spk * 0.5, 0.0, 0.8));

	base = mix(base, tint_color.rgb, tint_amount);
	base = mix(base, flash_color.rgb, flash_amount);
	ALBEDO = mix(base, dissolve_color.rgb, edge_glow * 0.75);
	// No environment reflection: the only gloss on hair is the stylised angel ring.
	SPECULAR = 0.0;

	float g = clamp(glow_boost, 0.0, 1.0);
	vec3 glow_emit = mix(base, vec3(1.0, 0.96, 0.88), 0.25) * (g * 0.36);
	EMISSION = base * (0.06 + emission_strength)
		+ sparkle_color.rgb * spk * 0.95
		+ glow_emit
		+ flash_color.rgb * flash_amount * 0.85
		+ dissolve_color.rgb * edge_glow * 2.2;
}

void light() {
	float vcol_on = step(0.5, use_vcol_mask);
	float crevice = clamp(vcol_mask.b * vcol_crevice_strength * vcol_on, 0.0, 1.0);
	float ndl = dot(NORMAL, LIGHT) - crevice * 0.42;
	float lit = smoothstep(
		cel_threshold - cel_smoothness,
		cel_threshold + cel_smoothness,
		ndl * ATTENUATION
	);
	vec3 lc = min(LIGHT_COLOR, vec3(1.15));
	vec3 shade = mix(shadow_tint.rgb, vec3(1.0), lit);
	DIFFUSE_LIGHT += ALBEDO * shade * lc * 0.78;

	// Anime angel-ring anisotropic highlight band (Kajiya-Kay inspired + serrated hair clumps)
	vec3 up_v = normalize(v_up_dir);
	vec3 flow = up_v - NORMAL * dot(up_v, NORMAL);
	float fl = length(flow);
	flow = fl > 0.001 ? flow / fl : vec3(0.0, 1.0, 0.0);
	vec3 half_v = normalize(LIGHT + VIEW);
	float tdoth = dot(flow, half_v);

	// Organic multi-frequency anime hair-clump notches along the angel-ring halo
	float ang = atan(local_pos.x, local_pos.z);
	float serrate = sin(ang * strand_freq) * 0.038
		+ sin(ang * (strand_freq * 1.85) + 2.1) * 0.022
		+ cos(ang * (strand_freq * 0.45) - 0.9) * 0.028;
	float band_d = abs(tdoth - (ring_shift + serrate));
	float ring_primary = smoothstep(ring_width, ring_width * 0.30, band_d);
	// Crisp narrow core inside the primary halo + delicate lower sheen ribbon
	float ring_core = smoothstep(ring_width * 0.45, ring_width * 0.12, band_d) * 0.42;
	float band2_d = abs(tdoth - (ring_shift - 0.15 + serrate * 0.55));
	float ring_secondary = smoothstep(ring_width * 0.72, ring_width * 0.22, band2_d) * 0.30;
	// Fade ring slightly on back/under surfaces and crevices
	float ndv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float ring_mask = (ring_primary + ring_core + ring_secondary) * (0.28 + 0.72 * lit)
		* smoothstep(0.10, 0.38, ndv) * (1.0 - crevice * 0.6);
	vec3 hi_col = mix(ring_color.rgb, ALBEDO * 1.35, 0.22);
	SPECULAR_LIGHT += hi_col * ring_mask * ring_strength * lc * 0.65;

	// Silky anime rim light
	float g = clamp(glow_boost, 0.0, 1.0);
	float rim = pow(1.0 - ndv, rim_power) * (rim_strength + g * 0.45) * (0.30 + 0.70 * lit);
	SPECULAR_LIGHT += rim_color.rgb * rim * lc * 0.58;
}
