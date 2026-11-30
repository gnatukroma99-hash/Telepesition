shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, ambient_light_disabled, depth_draw_never, blend_mix;

uniform sampler2D albedo_tex : source_color, filter_linear, repeat_disable;
uniform vec4 outline_color : source_color = vec4(0.14, 0.07, 0.22, 1.0);
uniform float outline_strength : hint_range(0.0, 1.0) = 0.72;
uniform float emissive_boost : hint_range(0.5, 2.5) = 1.12;
uniform int billboard : hint_range(0, 1) = 1;

void vertex() {
	if (billboard == 1) {
		float sx = length(MODEL_MATRIX[0].xyz);
		float sy = length(MODEL_MATRIX[1].xyz);
		float sz = length(MODEL_MATRIX[2].xyz);
		float ang = INSTANCE_CUSTOM.x;
		float ca = cos(ang);
		float sa = sin(ang);
		mat4 mat_world = mat4(
			normalize(INV_VIEW_MATRIX[0]),
			normalize(INV_VIEW_MATRIX[1]),
			normalize(INV_VIEW_MATRIX[2]),
			MODEL_MATRIX[3]
		);
		mat4 rot_z = mat4(
			vec4(ca, -sa, 0.0, 0.0),
			vec4(sa, ca, 0.0, 0.0),
			vec4(0.0, 0.0, 1.0, 0.0),
			vec4(0.0, 0.0, 0.0, 1.0)
		);
		mat4 scl = mat4(
			vec4(sx, 0.0, 0.0, 0.0),
			vec4(0.0, sy, 0.0, 0.0),
			vec4(0.0, 0.0, sz, 0.0),
			vec4(0.0, 0.0, 0.0, 1.0)
		);
		MODELVIEW_MATRIX = VIEW_MATRIX * mat_world * rot_z * scl;
	}
}

void fragment() {
	vec4 tex = texture(albedo_tex, UV);
	float mask = smoothstep(0.12, 0.34, tex.a);
	float alpha = mask * COLOR.a;
	if (alpha <= 0.006) {
		discard;
	}
	float inner = smoothstep(0.32, 0.56, tex.a);
	vec3 fill_col = tex.rgb * COLOR.rgb * emissive_boost;
	vec3 dark_edge = mix(fill_col * 0.45, outline_color.rgb, 0.75);
	vec3 col = mix(dark_edge, fill_col, mix(1.0, inner, outline_strength));
	ALBEDO = col;
	ALPHA = alpha;
}
