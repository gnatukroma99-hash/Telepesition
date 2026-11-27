shader_type spatial;
render_mode cull_front, unshaded, shadows_disabled, ambient_light_disabled;

uniform vec4 outline_color : source_color = vec4(0.137, 0.075, 0.220, 1.0);
uniform float outline_width : hint_range(0.0, 0.05) = 0.0052;

void vertex() {
	VERTEX += NORMAL * outline_width;
}

void fragment() {
	ALBEDO = outline_color.rgb;
}
