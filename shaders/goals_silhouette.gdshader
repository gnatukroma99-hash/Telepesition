shader_type canvas_item;
render_mode unshaded;

void fragment() {
	vec4 sample_color = texture(TEXTURE, UV);
	COLOR = vec4(vec3(0.22, 0.16, 0.34), sample_color.a * COLOR.a);
}
