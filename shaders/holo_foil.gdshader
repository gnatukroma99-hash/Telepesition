shader_type canvas_item;

uniform float phase = 0.0;
uniform vec2 pointer_uv = vec2(0.5);
uniform float hover = 0.0;
uniform float sweep_time = -1.0;
uniform bool framed = true;
uniform bool locked = false;
uniform vec4 rarity_ink : source_color = vec4(0.93, 0.28, 0.60, 1.0);
uniform vec2 card_size = vec2(220.0);
uniform vec2 crop_scale = vec2(1.0);
uniform vec2 crop_center = vec2(0.5);
uniform float banner_height = 67.0;

varying vec4 canvas_tint;

void vertex() {
	canvas_tint = COLOR;
}

// Approximate screen-space distance in card pixels, shared by the metal and the inset.
float rim_distance(vec2 uv) {
	vec2 q = abs((uv - 0.5) * card_size) - card_size * 0.5 + vec2(11.0);
	return 9.5 - length(max(q, vec2(0.0))) - min(max(q.x, q.y), 0.0);
}

float engraved_line(float distance_px) {
	return 1.0 - smoothstep(0.0, 1.1, abs(distance_px));
}

void fragment() {
	vec2 uv = UV;
	vec2 art_uv = (uv - 0.5) * crop_scale + crop_center;
	vec4 art = texture(TEXTURE, framed ? art_uv : uv);
	vec3 col = art.rgb;
	float alpha = art.a;
	float shine = 0.0;
	float prism = 0.5;
	if (!locked) {
		float t = sweep_time < 0.0 ? TIME : sweep_time;
		float line = uv.x + 0.33 * uv.y;
		float travel = fract(t * 0.21 + phase) * 2.1 - 0.39;
		float sweep = (1.0 - smoothstep(0.0, 0.24, abs(line - travel))) * 0.48;
		vec2 d = uv - pointer_uv;
		float radius = length(d * vec2(clamp(card_size.x / card_size.y, 0.60, 1.65), 1.0));
		float spot = 1.0 - smoothstep(0.035, 0.62, radius);
		float streak = 1.0 - smoothstep(0.012, 0.21, abs(d.x + 0.33 * d.y));
		shine = mix(sweep, spot * (0.35 + 0.65 * streak), hover);
		prism = clamp(0.44 + 0.78 * (uv.y - uv.x * 0.55) + 0.35 * d.x * hover, 0.0, 1.0);
	}
	vec3 spectrum = mix(vec3(0.58, 0.96, 1.0), vec3(1.0, 0.67, 0.92), prism);

	if (framed) {
		float edge = rim_distance(uv);
		float opening = smoothstep(7.2, 8.4, edge);
		float polished = 0.44 + 0.24 * (1.0 - uv.y) + 0.15 * uv.x;
		vec3 enamel = mix(vec3(0.064, 0.034, 0.12), rarity_ink.rgb, polished);
		if (locked) {
			float gray = dot(col, vec3(0.299, 0.587, 0.114));
			vec3 ink = mix(vec3(0.08, 0.048, 0.16), vec3(0.34, 0.26, 0.51), gray * 0.86);
			col = mix(col, ink, 0.94);
			enamel *= 0.56;
		}
		float bevel = engraved_line(edge - 1.4) * (0.34 + 0.33 * (1.0 - uv.y));
		float inner = engraved_line(edge - 6.1) * 0.38;
		vec3 metal = mix(enamel, mix(rarity_ink.rgb, vec3(1.0, 0.91, 0.78), 0.60), bevel + inner);
		float engraving = 1.0 - smoothstep(0.08, 0.36, fract((uv.x - 0.65 * uv.y) * 51.0));
		metal = mix(metal, spectrum, shine * (0.61 + 0.22 * engraving));

		// The bottom is a printed name ribbon, with a fine rule and an inset fleck of foil.
		float foot = (1.0 - uv.y) * card_size.y;
		float band = 1.0 - smoothstep(banner_height - 1.0, banner_height + 0.8, foot);
		vec3 navy = vec3(0.075, 0.045, 0.15);
		vec3 ribbon = mix(navy, rarity_ink.rgb, (0.12 + 0.14 * uv.x) * (locked ? 0.50 : 1.0));
		col = mix(col, ribbon, band * 0.89);
		float rule = engraved_line(foot - banner_height) * 0.48;
		float diamond = abs((uv.x - 0.5) * card_size.x) + abs(foot - 12.0);
		float seal = (1.0 - smoothstep(2.4, 3.6, diamond)) * 0.74;
		col = mix(col, mix(rarity_ink.rgb, vec3(1.0, 0.89, 0.78), 0.34), max(rule, seal));
		col = mix(col, spectrum, shine * mix(0.185, 0.055, band));
		col = mix(metal, col, opening);
		alpha = smoothstep(-0.55, 0.55, edge);
	} else {
		col = mix(col, spectrum, shine * 0.24);
	}
	COLOR = vec4(col, alpha) * canvas_tint;
}
