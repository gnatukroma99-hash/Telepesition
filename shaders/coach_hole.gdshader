shader_type canvas_item;

uniform vec2 canvas_size = vec2(1280.0, 820.0);
uniform vec4 hole = vec4(0.0);
uniform float dim = 0.45;

void fragment() {
	vec2 p = UV * canvas_size;
	vec2 half_size = hole.zw * 0.5;
	float radius = min(18.0, min(half_size.x, half_size.y));
	vec2 q = abs(p - hole.xy - half_size) - half_size + vec2(radius);
	float distance = length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - radius;
	float outside = smoothstep(-1.0, 2.0, distance);
	float pulse = 0.65 + 0.25 * sin(TIME * 3.5);
	float ring = (1.0 - smoothstep(1.3, 3.8, abs(distance - 1.5))) * pulse;
	vec3 shade = mix(vec3(0.055, 0.025, 0.11), vec3(1.0, 0.84, 0.50), ring);
	COLOR = vec4(shade, max(outside * dim, ring));
}
