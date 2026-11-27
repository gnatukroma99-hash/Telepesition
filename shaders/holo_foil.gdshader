shader_type canvas_item;

uniform float speed : hint_range(0.2, 4.0) = 1.3;
uniform float intensity : hint_range(0.0, 1.0) = 0.32;
uniform vec4 tint_a : source_color = vec4(0.0, 0.9, 1.0, 1.0);
uniform vec4 tint_b : source_color = vec4(1.0, 0.25, 0.85, 1.0);

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	float wave = sin((UV.x * 5.0 + UV.y * 3.5) - TIME * speed * 2.2);
	float sheen = smoothstep(0.55, 1.0, wave);
	vec3 holo = mix(tint_a.rgb, tint_b.rgb, 0.5 + 0.5 * sin(TIME * 1.4 + UV.y * 4.0));
	tex.rgb = mix(tex.rgb, tex.rgb + holo * 0.65, sheen * intensity);
	COLOR = tex;
}
