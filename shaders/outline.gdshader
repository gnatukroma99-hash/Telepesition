shader_type spatial;
render_mode cull_front, unshaded, shadows_disabled, ambient_light_disabled;

uniform vec4 outline_color : source_color = vec4(0.137, 0.075, 0.220, 1.0);
uniform float outline_width : hint_range(0.0, 0.05) = 0.0052;
uniform float dissolve : hint_range(0.0, 1.0) = 0.0;
uniform vec4 dissolve_color : source_color = vec4(1.0, 0.88, 0.45, 1.0);
// Additive Legend3D uniform (default 0.0 -> exact Tubby3D width)
uniform float distance_scale : hint_range(0.0, 1.0) = 0.0;

varying vec3 local_pos;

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

void vertex() {
	local_pos = VERTEX;
	float w = outline_width;
	if (distance_scale > 0.001) {
		float cam_d = length((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
		float df = clamp(cam_d * 0.34, 0.55, 1.45);
		w = outline_width * mix(1.0, df, distance_scale);
	}
	VERTEX += NORMAL * w;
}

void fragment() {
	vec3 col = outline_color.rgb;
	if (dissolve > 0.001) {
		if (dissolve >= 0.999) {
			discard;
		}
		float dn = dissolve_noise(local_pos * 8.0) * 0.72 + dissolve_noise(local_pos * 16.0) * 0.28;
		float cut = dissolve * 1.14 - 0.14;
		if (dn < cut) {
			discard;
		}
		float edge_glow = 1.0 - smoothstep(0.0, 0.14, dn - cut);
		col = mix(col, dissolve_color.rgb * 1.4, edge_glow);
	}
	ALBEDO = col;
}
