shader_type canvas_item;
render_mode blend_disabled, unshaded;

uniform vec2 out_step = vec2(0.0078125, 0.0078125);

// 2x2 box downsample (single bilinear tap at each 2x2 texel-block centre),
// un-premultiply into straight RGBA8, and 2-ring GPU alpha-edge colour bleed
// so bilinear scaling and mipmaps never fringe against transparent black.
void fragment() {
	vec4 c = texture(TEXTURE, UV);
	if (c.a > 0.0015) {
		COLOR = vec4(min(c.rgb / c.a, vec3(1.0)), c.a);
	} else {
		vec4 acc = vec4(0.0);
		acc += texture(TEXTURE, UV + vec2(-out_step.x, -out_step.y));
		acc += texture(TEXTURE, UV + vec2(0.0, -out_step.y));
		acc += texture(TEXTURE, UV + vec2(out_step.x, -out_step.y));
		acc += texture(TEXTURE, UV + vec2(-out_step.x, 0.0));
		acc += texture(TEXTURE, UV + vec2(out_step.x, 0.0));
		acc += texture(TEXTURE, UV + vec2(-out_step.x, out_step.y));
		acc += texture(TEXTURE, UV + vec2(0.0, out_step.y));
		acc += texture(TEXTURE, UV + vec2(out_step.x, out_step.y));
		if (acc.a > 0.0015) {
			COLOR = vec4(min(acc.rgb / acc.a, vec3(1.0)), 0.0);
		} else {
			vec2 s2 = out_step * 2.0;
			acc += texture(TEXTURE, UV + vec2(-s2.x, 0.0));
			acc += texture(TEXTURE, UV + vec2(s2.x, 0.0));
			acc += texture(TEXTURE, UV + vec2(0.0, -s2.y));
			acc += texture(TEXTURE, UV + vec2(0.0, s2.y));
			acc += texture(TEXTURE, UV + vec2(-s2.x, -s2.y));
			acc += texture(TEXTURE, UV + vec2(s2.x, -s2.y));
			acc += texture(TEXTURE, UV + vec2(-s2.x, s2.y));
			acc += texture(TEXTURE, UV + vec2(s2.x, s2.y));
			if (acc.a > 0.0015) {
				COLOR = vec4(min(acc.rgb / acc.a, vec3(1.0)), 0.0);
			} else {
				COLOR = vec4(0.0);
			}
		}
	}
}
