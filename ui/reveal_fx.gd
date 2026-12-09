class_name RevealFx
extends RefCounted
## Procedural 2D canvas FX for RevealOverlay: additive radial rays, bloom aura,
## burst particles (scaled by GraphicsQuality.particle_count), and the Teletubby
## TV-egg capsule with antenna, ears, cel-shading, cracks, and glowing belly screen.
## Preallocates all arrays once; zero per-frame allocations.

const BASE_MAX_PARTICLES: int = 36
const PARTICLE_POOL_CAP: int = 64
const PRIMARY_RAYS: int = 10
const SECONDARY_RAYS: int = 10
const EGG_PTS: int = 32
const RUNE_TEX: Texture2D = preload("res://assets/afk/summon/rune_circle.jpg")
const CRACK_VECS: Array = [
	[Vector2(-0.28, -0.24), Vector2(-0.36, -0.38)],
	[Vector2(0.24, -0.24), Vector2(0.40, -0.34)],
	[Vector2(-0.44, 0.18), Vector2(-0.34, 0.16)],
	[Vector2(0.36, 0.44), Vector2(0.30, 0.24)],
]

var fx_time: float = 0.0
var aura_strength: float = 0.0
var aura_radius: float = 160.0
var rays_alpha: float = 0.0
var rays_angle: float = 0.0
var rune_alpha: float = 0.0
var rune_angle: float = 0.0
var screen_glow: float = 0.35
var crack_progress: float = 0.0
var rarity_col: Color = Color.WHITE
var prev_rarity_col: Color = Color.WHITE
var jump_ring_t: float = 0.0
var compact: bool = false
var show_ring: bool = false
var fx_center: Vector2 = Vector2(-1.0, -1.0)

var _particles_alive: int = 0
var _p_pos: PackedVector2Array = PackedVector2Array()
var _p_vel: PackedVector2Array = PackedVector2Array()
var _p_life: PackedFloat32Array = PackedFloat32Array()
var _p_max_life: PackedFloat32Array = PackedFloat32Array()
var _p_size: PackedFloat32Array = PackedFloat32Array()
var _p_col: PackedColorArray = PackedColorArray()
var _ray_poly: PackedVector2Array = PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
var _ray_cols: PackedColorArray = PackedColorArray([
	Color.WHITE, Color.TRANSPARENT, Color.TRANSPARENT,
])
var _egg_poly: PackedVector2Array = PackedVector2Array()
var _egg_outline: PackedVector2Array = PackedVector2Array()
var _star_poly: PackedVector2Array = PackedVector2Array()
var _bezel_sb: StyleBoxFlat = StyleBoxFlat.new()
var _scr_sb: StyleBoxFlat = StyleBoxFlat.new()
var _bloom_tex: GradientTexture2D
var _fx_canvas: Control
var _capsule_canvas: Control


func attach(fx_host: Node, capsule_pivot: Node) -> void:
	_init_buffers()
	_bloom_tex = _build_bloom_texture()
	var add_mat := CanvasItemMaterial.new()
	add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_fx_canvas = _make_canvas(fx_host, add_mat, _draw_fx)
	_capsule_canvas = _make_canvas(capsule_pivot, null, _draw_tv_egg_capsule)


func reset() -> void:
	_particles_alive = 0
	_p_life.fill(0.0)
	rays_alpha = 0.0
	rune_alpha = 0.0
	aura_strength = 0.0
	screen_glow = 0.35
	crack_progress = 0.0
	jump_ring_t = 0.0
	prev_rarity_col = rarity_col
	show_ring = false


func has_particles() -> bool:
	return _particles_alive > 0


func active_particle_count() -> int:
	return _particles_alive


func queue_redraw(need_fx: bool, need_cap: bool) -> void:
	if need_fx and is_instance_valid(_fx_canvas):
		_fx_canvas.queue_redraw()
	if need_cap and is_instance_valid(_capsule_canvas):
		_capsule_canvas.queue_redraw()


func spawn_burst(origin: Vector2, base_count: int, speed: float) -> void:
	var max_live: int = mini(
		GraphicsQuality.particle_count(BASE_MAX_PARTICLES), PARTICLE_POOL_CAP
	)
	var n: int = mini(GraphicsQuality.particle_count(base_count), max_live)
	var spawned: int = 0
	for i in range(max_live):
		if spawned >= n:
			break
		if _p_life[i] > 0.0 and spawned + _particles_alive < max_live:
			continue
		var ang: float = (TAU * float(spawned) / float(maxi(n, 1))) + randf_range(-0.22, 0.22)
		var spd: float = speed * randf_range(0.45, 1.15)
		_p_pos[i] = origin + Vector2(cos(ang), sin(ang)) * randf_range(10.0, 28.0)
		_p_vel[i] = Vector2(cos(ang), sin(ang)) * spd
		var max_l: float = randf_range(0.55, 1.05)
		_p_life[i] = max_l
		_p_max_life[i] = max_l
		_p_size[i] = randf_range(3.5, 7.2)
		_p_col[i] = rarity_col.lerp(Color.WHITE, randf_range(0.20, 0.70))
		spawned += 1
	_particles_alive = mini(PARTICLE_POOL_CAP, _particles_alive + spawned)


func step_particles(dt: float) -> void:
	var alive: int = 0
	for i in range(PARTICLE_POOL_CAP):
		var life: float = _p_life[i]
		if life <= 0.0:
			continue
		life -= dt
		_p_life[i] = life
		if life > 0.0:
			alive += 1
			var vel: Vector2 = _p_vel[i]
			vel.y += 120.0 * dt
			vel *= maxf(0.0, 1.0 - dt * 1.4)
			_p_vel[i] = vel
			_p_pos[i] = _p_pos[i] + vel * dt
	_particles_alive = alive


func _make_canvas(parent_node: Node, mat: Material, cb: Callable) -> Control:
	var c := _DrawProxyCanvas.new()
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.material = mat
	c.draw_cb = cb
	parent_node.add_child(c)
	return c


func _init_buffers() -> void:
	_p_pos.resize(PARTICLE_POOL_CAP)
	_p_vel.resize(PARTICLE_POOL_CAP)
	_p_life.resize(PARTICLE_POOL_CAP)
	_p_max_life.resize(PARTICLE_POOL_CAP)
	_p_size.resize(PARTICLE_POOL_CAP)
	_p_col.resize(PARTICLE_POOL_CAP)
	_egg_poly.resize(EGG_PTS)
	_egg_outline.resize(EGG_PTS + 1)
	_star_poly.resize(8)
	_bezel_sb.bg_color = Color("#d4d8eb")
	_bezel_sb.border_color = UiTokens.OUTLINE
	_bezel_sb.anti_aliasing = true
	_scr_sb.set_border_width_all(2)
	_scr_sb.anti_aliasing = true
	_particles_alive = 0
	_p_life.fill(0.0)


func _build_bloom_texture() -> GradientTexture2D:
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.24, 0.54, 1.0])
	grad.colors = PackedColorArray([
		Color(1, 1, 1, 1.0), Color(1, 1, 1, 0.52), Color(1, 1, 1, 0.14), Color(1, 1, 1, 0.0),
	])
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.width = 128
	tex.height = 128
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	return tex


func _draw_fx(canvas: Control) -> void:
	var sz: Vector2 = canvas.size
	if sz.x <= 4.0 or sz.y <= 4.0:
		return
	var center: Vector2 = fx_center if (fx_center.x >= 0.0 and fx_center.y >= 0.0) else sz * 0.5
	var half_diag: float = sz.length() * 0.5

	if rays_alpha > 0.005:
		var primary_n: int = GraphicsQuality.particle_count(PRIMARY_RAYS)
		var secondary_n: int = GraphicsQuality.particle_count(SECONDARY_RAYS)
		_draw_ray_ring(
			canvas, center, primary_n, half_diag * 0.62, rays_angle, 0.20,
			rarity_col.lerp(Color.WHITE, 0.25), rays_alpha * 0.55
		)
		_draw_ray_ring(
			canvas, center, secondary_n, half_diag * 0.48, -rays_angle * 0.65 + 0.16, 0.12,
			rarity_col.lerp(Color.WHITE, 0.45), rays_alpha * 0.38
		)

	if rune_alpha > 0.005 and RUNE_TEX != null:
		var r_rune: float = (176.0 if compact else 248.0) * (1.0 + 0.02 * sin(fx_time * 3.0))
		canvas.draw_set_transform(center, rune_angle, Vector2.ONE)
		var rune_col: Color = rarity_col.lerp(Color("#ffe082"), 0.52)
		rune_col.a = rune_alpha
		canvas.draw_texture_rect(
			RUNE_TEX, Rect2(-r_rune, -r_rune, r_rune * 2.0, r_rune * 2.0), false, rune_col
		)
		canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	if aura_strength > 0.005 and _bloom_tex != null:
		var pulse: float = 1.0 + 0.04 * sin(fx_time * 4.5)
		var r_out: float = aura_radius * pulse
		var out_rect := Rect2(center - Vector2(r_out, r_out), Vector2(r_out * 2.0, r_out * 2.0))
		canvas.draw_texture_rect(
			_bloom_tex, out_rect, false,
			Color(rarity_col.r, rarity_col.g, rarity_col.b, aura_strength * 0.65)
		)
		var r_in: float = r_out * 0.52
		var in_rect := Rect2(center - Vector2(r_in, r_in), Vector2(r_in * 2.0, r_in * 2.0))
		var core_c: Color = rarity_col.lerp(Color.WHITE, 0.62)
		core_c.a = aura_strength * 0.58
		canvas.draw_texture_rect(_bloom_tex, in_rect, false, core_c)
		if show_ring:
			var ring_col: Color = rarity_col.lerp(Color.WHITE, 0.42)
			ring_col.a = aura_strength * 0.55
			var base_r: float = (84.0 if compact else 104.0) * pulse
			canvas.draw_arc(center, base_r, 0.0, TAU, 48, ring_col, 2.5, true)
			# Swirling orbital energy ribbons (R03 motif)
			var orb_r: float = base_r * 1.38
			var a0: float = fx_time * 1.9
			var arc_hi: Color = rarity_col.lerp(Color.WHITE, 0.50)
			arc_hi.a = aura_strength * 0.62
			canvas.draw_arc(center, orb_r, a0, a0 + 2.1, 28, arc_hi, 4.0, true)
			var arc_prev: Color = prev_rarity_col.lerp(Color.WHITE, 0.35)
			arc_prev.a = aura_strength * (0.58 if jump_ring_t > 0.01 else 0.30)
			canvas.draw_arc(center, orb_r * 1.12, -a0 + 1.2, -a0 + 3.4, 28, arc_prev, 3.2, true)

	if jump_ring_t > 0.01:
		var exp_u: float = 1.0 - jump_ring_t
		var wave_r: float = lerpf(62.0 if compact else 78.0, 220.0 if compact else 290.0, exp_u)
		var wave_col: Color = rarity_col.lerp(Color.WHITE, 0.45)
		wave_col.a = jump_ring_t * 0.85
		canvas.draw_arc(center, wave_r, 0.0, TAU, 48, wave_col, 6.0 * jump_ring_t + 1.5, true)
		var prev_wave: Color = prev_rarity_col.lerp(Color.WHITE, 0.25)
		prev_wave.a = jump_ring_t * 0.55
		canvas.draw_arc(
			center, wave_r * 0.78, fx_time * 2.5, fx_time * 2.5 + 3.8, 36, prev_wave, 4.0, true
		)

	if _particles_alive > 0:
		for i in range(PARTICLE_POOL_CAP):
			var life: float = _p_life[i]
			if life <= 0.0:
				continue
			var frac: float = clampf(life / maxf(_p_max_life[i], 0.01), 0.0, 1.0)
			var c: Color = _p_col[i]
			c.a = frac * 0.90
			canvas.draw_circle(_p_pos[i], _p_size[i] * (0.35 + 0.65 * frac), c)


func _draw_ray_ring(
	canvas: Control, center: Vector2, count: int, ray_len: float,
	base_angle: float, width_frac: float, col: Color, peak_alpha: float,
) -> void:
	var n: int = maxi(1, count)
	var half_w: float = (TAU / float(n)) * width_frac
	_ray_cols[0] = Color(col.r, col.g, col.b, peak_alpha)
	_ray_cols[1] = Color(col.r, col.g, col.b, 0.0)
	_ray_cols[2] = Color(col.r, col.g, col.b, 0.0)
	for i in range(n):
		var ang: float = base_angle + TAU * float(i) / float(n)
		_ray_poly[0] = center
		_ray_poly[1] = center + Vector2(cos(ang - half_w), sin(ang - half_w)) * ray_len
		_ray_poly[2] = center + Vector2(cos(ang + half_w), sin(ang + half_w)) * ray_len
		canvas.draw_polygon(_ray_poly, _ray_cols)


func _draw_tv_egg_capsule(canvas: Control) -> void:
	var sz: Vector2 = canvas.size
	if sz.x <= 8.0 or sz.y <= 8.0:
		return
	var cx: float = sz.x * 0.5
	var cy: float = sz.y * 0.58
	var rx: float = sz.x * 0.37
	var ry: float = sz.y * 0.37
	var outline_c: Color = UiTokens.OUTLINE
	var lw: float = maxf(3.0, sz.x * 0.028)

	# Teletubby loop antenna on top
	var top_y: float = cy - ry * 0.94
	var stem_top := Vector2(cx, top_y - ry * 0.26)
	var loop_c := Vector2(cx, stem_top.y - ry * 0.22)
	var loop_r: float = rx * 0.24
	var ant_fill: Color = Color("#d8c2ff").lerp(rarity_col, 0.30)
	canvas.draw_line(Vector2(cx, top_y + 4.0), stem_top, outline_c, lw * 2.1, true)
	canvas.draw_line(Vector2(cx, top_y + 4.0), stem_top, ant_fill, lw * 1.15, true)
	canvas.draw_circle(loop_c, loop_r + lw * 0.65, outline_c)
	canvas.draw_circle(loop_c, loop_r, ant_fill)
	canvas.draw_circle(loop_c, loop_r * 0.54, rarity_col.lerp(Color.WHITE, 0.35 * screen_glow))

	# Plush side ear-nubs
	var ear_r: float = rx * 0.21
	for side: float in [-1.0, 1.0]:
		var ep := Vector2(cx + side * rx * 0.92, cy - ry * 0.14)
		canvas.draw_circle(ep, ear_r + lw * 0.55, outline_c)
		canvas.draw_circle(ep, ear_r, Color("#d7c4ff"))
		canvas.draw_circle(ep + Vector2(-side * ear_r * 0.15, 0.0), ear_r * 0.55, Color("#f2d0e6"))

	# Rounded egg shell with cel shade + jump split glow + specular highlight + outline
	var shell_col: Color = Color("#efe5ff").lerp(rarity_col, 0.36 + 0.26 * screen_glow)
	var shade_col: Color = shell_col.darkened(0.20)
	for i in range(EGG_PTS):
		var a: float = TAU * float(i) / float(EGG_PTS)
		var sy: float = sin(a)
		var pt := Vector2(cx + cos(a) * rx * (0.88 if sy < 0.0 else 1.04), cy + sy * ry)
		_egg_poly[i] = pt
		_egg_outline[i] = pt
	_egg_outline[EGG_PTS] = _egg_poly[0]
	canvas.draw_colored_polygon(_egg_poly, shell_col)
	if jump_ring_t > 0.04 and prev_rarity_col != rarity_col:
		var prev_c: Color = prev_rarity_col
		prev_c.a = clampf(jump_ring_t * 0.78, 0.0, 0.78)
		canvas.draw_arc(
			Vector2(cx - rx * 0.14, cy), rx * 0.62, PI * 0.55, PI * 1.48, 18,
			prev_c, rx * 0.42, true
		)
	canvas.draw_arc(
		Vector2(cx + rx * 0.04, cy + ry * 0.05), rx * 0.80, 0.15, 2.35, 20,
		Color(shade_col.r, shade_col.g, shade_col.b, 0.45), rx * 0.22, true
	)
	canvas.draw_circle(Vector2(cx - rx * 0.34, cy - ry * 0.46), rx * 0.16, Color(1, 1, 1, 0.52))
	canvas.draw_circle(Vector2(cx - rx * 0.44, cy - ry * 0.26), rx * 0.07, Color(1, 1, 1, 0.45))
	canvas.draw_polyline(_egg_outline, outline_c, lw * 1.25, true)

	# Glowing cracks during Phase 3 GLOW
	if crack_progress > 0.02:
		var glow_c := Color(rarity_col.r, rarity_col.g, rarity_col.b, crack_progress * 0.55)
		var core_c: Color = rarity_col.lerp(Color.WHITE, 0.65)
		core_c.a = clampf(crack_progress * 1.15, 0.0, 1.0)
		for pair_v in CRACK_VECS:
			var pair: Array = pair_v
			var orig: Vector2 = pair[0]
			var dir_v: Vector2 = pair[1]
			var p0 := Vector2(cx + rx * orig.x, cy + ry * orig.y)
			var p1 := Vector2(
				cx + rx * (orig.x + dir_v.x * crack_progress),
				cy + ry * (orig.y + dir_v.y * crack_progress)
			)
			canvas.draw_line(p0, p1, glow_c, 6.0, true)
			canvas.draw_line(p0, p1, core_c, 2.8, true)

	# Teletubby Belly TV Screen + glowing rarity window + 4-point star
	var tv_w: float = rx * 1.12
	var tv_h: float = ry * 0.78
	var tv_rect := Rect2(cx - tv_w * 0.5, cy - tv_h * 0.34, tv_w, tv_h)
	_bezel_sb.set_border_width_all(int(maxf(2.0, lw * 0.9)))
	_bezel_sb.set_corner_radius_all(int(tv_h * 0.24))
	canvas.draw_style_box(_bezel_sb, tv_rect)
	var scr_rect: Rect2 = tv_rect.grow(-maxf(6.0, tv_w * 0.10))
	_scr_sb.bg_color = rarity_col.lerp(Color.WHITE, 0.22 + 0.55 * screen_glow)
	_scr_sb.border_color = rarity_col.darkened(0.28)
	_scr_sb.set_corner_radius_all(int(scr_rect.size.y * 0.22))
	canvas.draw_style_box(_scr_sb, scr_rect)

	var sc_c: Vector2 = scr_rect.get_center()
	var sr_out: float = minf(scr_rect.size.x, scr_rect.size.y) * (0.32 + 0.08 * screen_glow)
	for k in range(8):
		var a: float = float(k) * PI * 0.25
		_star_poly[k] = sc_c + Vector2(cos(a), sin(a)) * (sr_out if k % 2 == 0 else sr_out * 0.36)
	canvas.draw_colored_polygon(_star_poly, Color(1.0, 1.0, 1.0, 0.78 + 0.22 * screen_glow))
	canvas.draw_line(
		scr_rect.position + Vector2(scr_rect.size.x * 0.16, scr_rect.size.y * 0.22),
		scr_rect.position + Vector2(scr_rect.size.x * 0.38, scr_rect.size.y * 0.22),
		Color(1.0, 1.0, 1.0, 0.65), 2.5, true
	)


class _DrawProxyCanvas extends Control:
	var draw_cb: Callable

	func _draw() -> void:
		if draw_cb.is_valid():
			draw_cb.call(self)
