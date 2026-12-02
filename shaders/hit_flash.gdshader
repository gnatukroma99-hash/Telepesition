shader_type canvas_item;

uniform float flash_amount : hint_range(0.0, 1.0) = 0.0;
uniform vec4 flash_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float glitch_amount : hint_range(0.0, 1.0) = 0.0;
uniform vec4 tint_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float tint_amount : hint_range(0.0, 1.0) = 0.0;
uniform float dissolve_amount : hint_range(0.0, 1.0) = 0.0;

varying vec4 v_color;

void vertex() {
	v_color = COLOR;
}

void fragment() {
	if (glitch_amount > 0.01) {
		vec2 uv = UV;
		float slice = floor(uv.y * 24.0);
		float off = sin(slice * 19.3 + TIME * 40.0) * 0.03 * glitch_amount;
		uv.x += off;
		vec4 tex = texture(TEXTURE, uv);
		float r = texture(TEXTURE, uv + vec2(0.012 * glitch_amount, 0.0)).r;
		float b = texture(TEXTURE, uv - vec2(0.012 * glitch_amount, 0.0)).b;
		tex.r = mix(tex.r, r, 0.7);
		tex.b = mix(tex.b, b, 0.7);
		COLOR = tex * v_color;
	}
	COLOR.rgb = mix(COLOR.rgb, tint_color.rgb, tint_amount);
	COLOR.rgb = mix(COLOR.rgb, flash_color.rgb, flash_amount);
	if (dissolve_amount > 0.001) {
		COLOR.rgb = mix(COLOR.rgb, vec3(1.0, 0.92, 0.55), dissolve_amount * 0.75);
		COLOR.a *= (1.0 - dissolve_amount);
	}
}
