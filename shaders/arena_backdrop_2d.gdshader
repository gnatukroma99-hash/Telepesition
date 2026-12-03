shader_type canvas_item;
render_mode unshaded, blend_disabled;

uniform vec4 zenith : source_color;
uniform vec4 haze : source_color;
uniform vec4 far_hills : source_color;
uniform vec4 ground : source_color;
uniform bool night = true;
uniform float aspect = 2.4;
uniform vec2 shake = vec2(0.0);
uniform float drift = 0.0;

float hash_cell(vec2 p) {
	p = fract(p * vec2(0.1031, 0.11369));
	p += dot(p, p.yx + 33.33);
	return fract((p.x + p.y) * p.x);
}

float star_field(vec2 uv) {
	vec2 grid = uv * vec2(clamp(aspect, 1.0, 6.0) * 11.0, 11.0);
	vec2 cell = floor(grid);
	float seed = hash_cell(cell);
	vec2 offset = vec2(hash_cell(cell + 17.2), hash_cell(cell - 8.3)) * 0.62 + 0.19;
	vec2 p = abs(fract(grid) - offset);
	float st = 1.0 - smoothstep(0.01, 0.063, length(p));
	vec2 cross_shape = smoothstep(vec2(0.043, 0.014), vec2(0.14, 0.032), p);
	vec2 cross_other = smoothstep(vec2(0.014, 0.043), vec2(0.032, 0.14), p);
	float rays = max((1.0-cross_shape.x)*(1.0-cross_shape.y), (1.0-cross_other.x)*(1.0-cross_other.y));
	return (st * 0.57 + rays * step(0.987, seed) * 0.20) * smoothstep(0.79, 1.0, seed);
}

void fragment() {
	vec2 far_uv = UV - shake * 0.18 - vec2(drift * 0.25, 0.0);
	vec2 mid_uv = UV - shake * 0.40 - vec2(drift * 0.52, 0.0);
	vec2 near_uv = UV - shake * 0.68 - vec2(drift, 0.0);
	float y = far_uv.y;
	vec3 col = mix(zenith.rgb, haze.rgb, smoothstep(-0.18, 0.57, y));
	float afterglow = 1.0 - smoothstep(0.0, 0.20, abs(y - 0.40));
	col += afterglow * (0.53 + 0.47 * sin(far_uv.x * 2.1 + 0.12)) * (night ? 0.055 : 0.052);
	if (night) {
		col += vec3(0.90, 0.95, 1.0) * star_field(far_uv) * (1.0 - smoothstep(0.19, 0.52, y));
	}

	float d0 = y - (0.439 + 0.044 * sin(far_uv.x * 6.6 + 0.50) + 0.018 * cos(far_uv.x * 16.0));
	float d1 = mid_uv.y - (0.527 + 0.062 * sin(mid_uv.x * 6.9 + 0.63)
		+ 0.023 * sin(mid_uv.x * 14.2 + 0.8));
	float d2 = near_uv.y - (0.655 + 0.057 * sin(near_uv.x * 5.65 + 0.3)
		+ 0.026 * sin(near_uv.x * 13.95 - 0.78));
	vec3 far = mix(far_hills.rgb, haze.rgb, (1.0 - smoothstep(0.0, 0.15, d0)) * 0.38);
	vec3 mid = mix(ground.rgb, far_hills.rgb, (1.0 - smoothstep(0.0, 0.28, d1)) * 0.54 + 0.12);
	vec3 near = ground.rgb * mix(1.08, 0.79, smoothstep(0.0, 0.50, d2));
	col = mix(col, far, smoothstep(-0.009, 0.013, d0));
	col = mix(col, mid, smoothstep(-0.008, 0.009, d1));
	col = mix(col, near, smoothstep(-0.006, 0.008, d2));

	vec2 v = (UV * 2.0 - 1.0) * vec2(0.94, 0.61);
	float vignette = smoothstep(0.44, 1.24, length(v));
	col *= 1.0 - vignette * (night ? 0.47 : 0.17);
	float dither = fract(52.9829189 * fract(dot(floor(FRAGCOORD.xy), vec2(0.06711056, 0.00583715))));
	col += (dither - 0.5) * 0.005;
	COLOR = vec4(col, 1.0);
}
