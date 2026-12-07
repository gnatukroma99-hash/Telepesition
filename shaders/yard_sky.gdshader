shader_type canvas_item;
render_mode unshaded;

uniform vec2 panel_size = vec2(900.0, 190.0);
uniform int phase = 2;
uniform float breeze = 0.0;
uniform float snow : hint_range(0.0, 1.0) = 0.0;

float hash2(vec2 p) {
	vec3 t = fract(vec3(p.xyx) * 0.1031);
	t += dot(t, t.yzx + 33.33);
	return fract((t.x + t.y) * t.z);
}

float disc(vec2 p, float radius) {
	return 1.0 - smoothstep(radius - 0.6, radius + 0.6, length(p));
}

float line_mask(float value, float radius) {
	return 1.0 - smoothstep(radius, radius + 0.65, abs(value));
}

float snow_layer(vec2 p, float cell_size, float speed, float radius, float salt) {
	p -= vec2(sin(breeze * 0.42 + p.y * 0.006 + salt) * 8.0, breeze * speed);
	vec2 cell = floor(p / cell_size);
	vec2 h = vec2(hash2(cell + salt), hash2(cell + salt + 17.3));
	vec2 d = (fract(p / cell_size) - (0.2 + h * 0.6)) * cell_size;
	return (1.0 - smoothstep(radius * 0.30, radius + 0.75, length(d))) * step(0.36, h.x);
}

void fragment() {
	vec2 p = UV * panel_size;
	float height = panel_size.y;
	float x = UV.x;
	vec3 zenith = vec3(0.107, 0.115, 0.290);
	vec3 horizon = vec3(0.403, 0.297, 0.568);
	vec3 rim = vec3(0.535, 0.606, 0.565);
	vec3 grass = vec3(0.105, 0.261, 0.284);
	vec3 valley = vec3(0.225, 0.414, 0.437);
	if (phase == 0) {
		zenith = vec3(0.371, 0.619, 0.829);
		horizon = vec3(0.900, 0.877, 0.779);
		rim = vec3(0.739, 0.830, 0.573);
		grass = vec3(0.225, 0.472, 0.392);
		valley = vec3(0.426, 0.658, 0.556);
	} else if (phase == 1) {
		zenith = vec3(0.276, 0.195, 0.435);
		horizon = vec3(0.981, 0.595, 0.437);
		rim = vec3(0.762, 0.672, 0.461);
		grass = vec3(0.158, 0.300, 0.290);
		valley = vec3(0.340, 0.480, 0.424);
	}
	vec3 sky = mix(zenith, horizon, smoothstep(0.03, 0.78, UV.y));
	float orb_y = phase == 1 ? 0.47 : 0.23;
	vec2 orb = p - vec2(panel_size.x - min(50.0, panel_size.x * 0.14), height * orb_y);
	float orb_radius = min(22.0, height * 0.13);
	vec3 gold = phase == 2 ? vec3(0.977, 0.907, 0.748) : vec3(1.000, 0.891, 0.654);
	float glow = max(0.0, 1.0 - length(orb) / (orb_radius * 3.0));
	sky = mix(sky, gold, glow * glow * 0.24);
	float body = disc(orb, orb_radius);
	if (phase == 2) {
		body *= 1.0 - disc(orb - vec2(orb_radius * 0.48, -orb_radius * 0.35), orb_radius * 0.94);
	}
	sky = mix(sky, gold, body);
	if (phase != 0) {
		vec2 star_pos = p / vec2(38.0, 28.0);
		float seed = hash2(floor(star_pos));
		vec2 star = (fract(star_pos) - vec2(0.30 + seed * 0.35, fract(seed * 11.2) * 0.55 + 0.2));
		star *= vec2(38.0, 28.0);
		float speck = disc(star, 0.6 + seed * 0.6);
		float cross = line_mask(star.x, 0.2) * line_mask(star.y, 3.2);
		cross = max(cross, line_mask(star.y, 0.2) * line_mask(star.x, 2.5));
		if (seed > 0.93) { speck = max(speck, cross); }
		float density = step(phase == 2 ? 0.48 : 0.79, seed);
		float twinkle = 0.55 + 0.21 * sin(breeze * 1.2 + seed * 22.0);
		float alpha = density * speck * twinkle * (1.0 - smoothstep(0.44, 0.68, UV.y));
		sky = mix(sky, gold, alpha * (1.0 - body));
	}
	// Two veils of clouds, shaped into thin ribbons by the elevation profile.
	float curl = sin(x * 17.0 + 0.3) * sin(x * 7.0 - 1.5);
	float cloud_y = abs(UV.y - 0.42 - curl * 0.077);
	float clouds = (1.0 - smoothstep(0.006, 0.032, cloud_y));
	clouds *= smoothstep(0.0, 0.32, sin(x * 38.0 + 0.8) + 0.56 * sin(x * 17.0));
	sky = mix(sky, mix(horizon, vec3(1.0, 0.93, 0.86), 0.6), clouds * (phase == 2 ? 0.09 : 0.20));
	float back_y = height * (0.70 + 0.047 * sin(x * 12.5 + 0.4) + 0.016 * cos(x * 27.0));
	float mid_y = height * (0.77 + 0.058 * sin(x * 10.0 + 1.0));
	sky = mix(sky, mix(horizon, valley, 0.57), smoothstep(-0.5, 1.0, p.y - back_y));
	sky = mix(sky, valley, smoothstep(-0.5, 1.0, p.y - mid_y));
	// The character feet use the same hill formula as the visible path.
	float hill_y = height * (0.81 - 0.10 * sin(x * 3.14159265) + 0.026 * sin(x * 10.0));
	float land = p.y - hill_y;
	vec3 field = mix(valley, grass, smoothstep(-4.0, height * 0.28, land));
	field = mix(field, rim, 0.79 * (1.0 - smoothstep(1.0, 3.0, land)));
	field = mix(field, rim, 0.18 * (1.0 - smoothstep(14.0, 23.0, land)));
	field += (hash2(floor(p * 0.65)) - 0.5) * 0.037;
	sky = mix(sky, field, smoothstep(-0.75, 0.65, land));
	if (land > 3.0) {
		vec2 cell = vec2(p.x / 17.0, land / 15.0);
		float seed = hash2(floor(cell) + vec2(3.0, 17.0));
		vec2 tuft = fract(cell) * vec2(17.0, 15.0) - vec2(5.0 + seed * 6.0, 12.0);
		float blade_y = clamp(-tuft.y, 0.0, 7.0);
		float wind = sin(breeze * 1.5 + p.x * 0.032 + seed * 5.0) * 0.29;
		float blade = line_mask(tuft.x - blade_y * (0.22 + wind), 0.42);
		blade = max(blade, line_mask(tuft.x + blade_y * (0.62 - wind), 0.28));
		blade *= (1.0 - smoothstep(5.1, 7.0, -tuft.y)) * step(tuft.y, 0.0) * step(0.34, seed);
		sky = mix(sky, rim, blade * 0.55);
		if (seed > 0.87) {
			float flower = disc(tuft - vec2(1.3 + wind * 6.0, -6.0), 1.25);
			sky = mix(sky, mix(gold, vec3(0.93, 0.69, 0.82), fract(seed * 65.0)), flower * 0.86);
		}
	}
	if (snow > 0.0) {
		vec3 frost = mix(vec3(0.79, 0.86, 0.95), vec3(0.96, 0.98, 1.0), phase == 0 ? 0.8 : 0.2);
		float rim_snow = (1.0 - smoothstep(1.0, 4.0, abs(land))) * 0.78;
		sky = mix(sky, frost, rim_snow * snow);
		float flakes = snow_layer(p, 62.0, 10.0, 1.1, 5.7) * 0.50;
		flakes += snow_layer(p, 86.0, 18.0, 1.9, 19.3) * 0.86;
		sky = mix(sky, vec3(0.95, 0.98, 1.0), min(1.0, flakes) * snow);
	}
	vec2 box = abs(p - panel_size * 0.5) - panel_size * 0.5 + vec2(10.0);
	float curve = length(max(box, vec2(0.0))) + min(max(box.x, box.y), 0.0) - 10.0;
	float edge = smoothstep(-2.0, -0.55, curve);
	sky = mix(sky, mix(rim, gold, 0.5), edge * 0.46);
	COLOR = vec4(sky, 1.0 - smoothstep(-0.7, 0.35, curve));
}
