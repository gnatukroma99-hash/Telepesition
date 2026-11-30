shader_type spatial;
render_mode ambient_light_disabled;

uniform vec4 albedo_color : source_color = vec4(0.32, 0.78, 0.26, 1.0);
uniform vec4 shadow_tint : source_color = vec4(0.56, 0.62, 0.78, 1.0);
uniform float cel_threshold : hint_range(-0.5, 0.5) = 0.08;
uniform float cel_smoothness : hint_range(0.001, 0.25) = 0.06;
uniform vec4 rim_color : source_color = vec4(1.0, 0.98, 0.90, 1.0);
uniform float rim_power : hint_range(1.0, 8.0) = 3.2;
uniform float rim_strength : hint_range(0.0, 1.5) = 0.24;
uniform vec4 emission_color : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform float emission_strength : hint_range(0.0, 3.0) = 0.0;
uniform float ambient_boost : hint_range(0.0, 1.0) = 0.16;
uniform vec4 horizon_color : source_color = vec4(0.76, 0.90, 1.0, 1.0);
uniform float fog_start : hint_range(0.0, 100.0) = 16.0;
uniform float fog_end : hint_range(1.0, 160.0) = 62.0;
uniform float fog_max : hint_range(0.0, 1.0) = 0.62;
uniform float wind_strength : hint_range(0.0, 0.4) = 0.0;
uniform float wind_speed : hint_range(0.2, 6.0) = 2.2;
uniform float instance_color_mix : hint_range(0.0, 1.0) = 0.0;

varying float v_fog;
varying vec3 v_inst_col;

void vertex() {
	v_inst_col = COLOR.rgb;
	vec3 pos = VERTEX;
	if (wind_strength > 0.0001) {
		vec3 wpos = (MODEL_MATRIX * vec4(pos, 1.0)).xyz;
		float h_w = clamp(pos.y * 2.2, 0.0, 1.0);
		float phase = wpos.x * 0.75 + wpos.z * 0.62 + TIME * wind_speed;
		pos.x += sin(phase) * wind_strength * h_w;
		pos.z += cos(phase * 0.83) * wind_strength * 0.55 * h_w;
		VERTEX = pos;
	}
	vec3 view_pos = (MODELVIEW_MATRIX * vec4(pos, 1.0)).xyz;
	float dist = length(view_pos);
	float t = clamp((dist - fog_start) / max(fog_end - fog_start, 0.001), 0.0, 1.0);
	v_fog = t * t * (3.0 - 2.0 * t) * fog_max;
}

void fragment() {
	float keep = 1.0 - v_fog;
	vec3 base = mix(albedo_color.rgb, albedo_color.rgb * v_inst_col, instance_color_mix);
	ALBEDO = base * keep;
	EMISSION = (base * ambient_boost + emission_color.rgb * emission_strength) * keep
		+ horizon_color.rgb * v_fog;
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
	float ndv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float rim = pow(1.0 - ndv, rim_power) * rim_strength * (0.25 + 0.75 * lit);
	SPECULAR_LIGHT += rim_color.rgb * rim * lc * 0.48 * (1.0 - v_fog);
}
