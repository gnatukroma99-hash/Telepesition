shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, ambient_light_disabled, depth_draw_never, blend_add;

uniform sampler2D albedo_tex : source_color, filter_linear, repeat_disable;
uniform float intensity : hint_range(0.2, 4.0) = 1.65;
uniform float core_hot : hint_range(0.0, 1.0) = 0.45;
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
	float alpha = tex.a * COLOR.a;
	if (alpha <= 0.004) {
		discard;
	}
	vec3 col = tex.rgb * COLOR.rgb;
	float hot = smoothstep(0.55, 0.92, tex.a) * core_hot;
	col = mix(col, vec3(1.0), hot);
	ALBEDO = col * intensity;
	ALPHA = alpha;
}
