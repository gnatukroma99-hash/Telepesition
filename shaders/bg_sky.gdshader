shader_type canvas_item;

uniform vec4 top_col : source_color = vec4(0.11, 0.07, 0.24, 1.0);
uniform vec4 bot_col : source_color = vec4(0.27, 0.14, 0.44, 1.0);
uniform vec4 aurora_col : source_color = vec4(0.45, 0.85, 1.0, 1.0);
uniform float night_mode : hint_range(0.0, 1.0) = 1.0;
uniform bool evening = false;
uniform float snow : hint_range(0.0, 1.0) = 0.0;

float snow_layer(vec2 p, float cell_size, float speed, float radius, float salt) {
	p -= vec2(sin(TIME * 0.42 + p.y * 0.006 + salt) * 10.0, TIME * speed);
	vec2 cell = floor(p / cell_size);
	vec2 h = fract(sin(vec2(dot(cell, vec2(127.1, 311.7)),
		dot(cell, vec2(269.5, 183.3))) + salt) * 43758.5453);
	vec2 d = (fract(p / cell_size) - (0.2 + h * 0.6)) * cell_size;
	return (1.0 - smoothstep(radius * 0.30, radius + 0.85, length(d))) * step(0.36, h.x);
}

void fragment() {
	vec3 col = mix(top_col.rgb, bot_col.rgb, UV.y);
	float wave = sin(UV.x * 6.0 + TIME * 0.55) * 0.08 + cos(UV.x * 11.0 - TIME * 0.35) * 0.04;
	float band = exp(-pow((UV.y - 0.34 - wave) * 6.5, 2.0));
	col += aurora_col.rgb * band * (0.26 * night_mode + 0.08);
	float starlight = night_mode;
	if (evening) {
		vec3 zenith = vec3(0.115, 0.080, 0.245);
		vec3 twilight = vec3(0.370, 0.195, 0.390);
		vec3 horizon = vec3(0.815, 0.400, 0.295);
		col = mix(zenith, twilight, smoothstep(0.02, 0.83, UV.y));
		float glow = 1.0 - smoothstep(0.09, 0.78, abs(UV.x - 0.67));
		col = mix(col, horizon, smoothstep(0.36, 1.02, UV.y) * (0.60 + 0.40 * glow));
		float drift = UV.y - 0.57 + 0.045 * sin(UV.x * 4.5 + 0.5);
		col += vec3(0.17, 0.085, 0.055) * exp(-pow(drift * 17.0, 2.0)) * glow;
		starlight = 0.65 * (1.0 - smoothstep(0.14, 0.46, UV.y));
	}
	// Soft twinkling stars in upper sky
	vec2 grid = vec2(48.0, 28.0);
	vec2 g = floor(UV * grid);
	float rnd = fract(sin(dot(g, vec2(12.9898, 78.233))) * 43758.5453);
	if (rnd > 0.965 && UV.y < 0.65) {
		vec2 cell = fract(UV * grid);
		// Independent hash per cell: rnd itself is always > 0.965 here, so it can't place the dot.
		vec2 h = fract(sin(vec2(dot(g, vec2(127.1, 311.7)), dot(g, vec2(269.5, 183.3)))) * 43758.5453);
		vec2 c = h * 0.6 + 0.2;
		vec2 d = cell - c;
		float cell_aspect = (SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x) * (grid.y / grid.x);
		d.x *= cell_aspect;
		float star = smoothstep(0.09, 0.0, length(d));
		float tw = 0.5 + 0.5 * sin(TIME * 3.0 + rnd * 90.0);
		col += vec3(1.0, 0.96, 0.85) * star * tw * starlight * 0.65;
	}
	if (snow > 0.0) {
		vec2 p = UV / SCREEN_PIXEL_SIZE;
		float far_flakes = snow_layer(p, 72.0, 13.0, 1.25, 5.7) * 0.50;
		float near_flakes = snow_layer(p, 112.0, 24.0, 2.20, 19.3) * 0.86;
		col = mix(col, vec3(0.95, 0.98, 1.0), min(1.0, far_flakes + near_flakes) * snow);
	}
	COLOR = vec4(col, 1.0);
}
