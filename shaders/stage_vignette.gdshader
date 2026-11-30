shader_type canvas_item;

uniform vec4 vignette_color : source_color = vec4(0.08, 0.05, 0.18, 1.0);
uniform float intensity : hint_range(0.0, 1.0) = 0.24;
uniform float softness : hint_range(0.1, 1.0) = 0.58;
uniform vec4 flash_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float flash_alpha : hint_range(0.0, 0.5) = 0.0;

void fragment() {
	vec2 centered = (UV - vec2(0.5)) * vec2(1.45, 1.85);
	float dist = length(centered);
	float vig = smoothstep(1.0 - softness, 1.28, dist) * intensity;
	float edge_flash = smoothstep(0.45, 1.15, dist) * flash_alpha;
	vec3 col = mix(vignette_color.rgb, flash_color.rgb, clamp(edge_flash * 2.5, 0.0, 1.0));
	float a = clamp(vig + edge_flash, 0.0, 0.85);
	COLOR = vec4(col, a);
}
