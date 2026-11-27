shader_type canvas_item;

uniform float flash_amount : hint_range(0.0, 1.0) = 0.0;
uniform vec4 flash_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float glitch_amount : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec2 uv = UV;
	if (glitch_amount > 0.01) {
		float slice = floor(uv.y * 24.0);
		float off = sin(slice * 19.3 + TIME * 40.0) * 0.03 * glitch_amount;
		uv.x += off;
	}
	vec4 tex = texture(TEXTURE, uv);
	if (glitch_amount > 0.01) {
		float r = texture(TEXTURE, uv + vec2(0.012 * glitch_amount, 0.0)).r;
		float b = texture(TEXTURE, uv - vec2(0.012 * glitch_amount, 0.0)).b;
		tex.r = mix(tex.r, r, 0.7);
		tex.b = mix(tex.b, b, 0.7);
	}
	tex.rgb = mix(tex.rgb, flash_color.rgb, flash_amount);
	COLOR = tex;
}
