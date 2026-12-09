class_name SummonPortalBackdrop
extends Control
## Painted alchemy room backdrop with a slowly rotating additive golden rune circle,
## pulsing warm portal core and pooled rising motes (0 per-frame allocations).

const ROOM_TEX: Texture2D = preload("res://assets/afk/summon/lab_room.jpg")
const RUNE_TEX: Texture2D = preload("res://assets/afk/summon/rune_circle.jpg")
const BASE_MOTES: int = 22
const MOTE_POOL: int = 28

const COL_NORMAL_CORE: Color = Color("#ffe58a")
const COL_NORMAL_AURA: Color = Color("#f59e0b")
const COL_STAR_CORE: Color = Color("#f5d0fe")
const COL_STAR_AURA: Color = Color("#c084fc")

var _kind: String = "normal"
var _center_ratio: Vector2 = Vector2(0.58, 0.48)
var _angle: float = 0.0
var _time: float = 0.0
var _flash: float = 0.0
var _animating: bool = false
var _compact: bool = false
var _mote_count: int = 0

var _m_pos: PackedVector2Array = PackedVector2Array()
var _m_spd: PackedFloat32Array = PackedFloat32Array()
var _m_phase: PackedFloat32Array = PackedFloat32Array()
var _m_size: PackedFloat32Array = PackedFloat32Array()

var _bloom_tex: GradientTexture2D
var _vignette_tex: GradientTexture2D
var _add_layer: Control


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	_bloom_tex = _make_radial_bloom()
	_vignette_tex = _make_bottom_vignette()
	_init_motes()
	_build_additive_stage()
	resized.connect(_on_resized)
	set_process(false)


func set_banner_kind(kind: String) -> void:
	_kind = kind
	queue_redraw()
	if is_instance_valid(_add_layer):
		_add_layer.queue_redraw()


func set_center_ratio(ratio: Vector2) -> void:
	_center_ratio = ratio
	queue_redraw()
	if is_instance_valid(_add_layer):
		_add_layer.queue_redraw()


func set_compact(on: bool) -> void:
	_compact = on
	_refresh_mote_budget()
	queue_redraw()
	if is_instance_valid(_add_layer):
		_add_layer.queue_redraw()


func set_animating(on: bool) -> void:
	_animating = on
	set_process(on)
	if on:
		_refresh_mote_budget()
		if is_instance_valid(_add_layer):
			_add_layer.queue_redraw()


func pulse_portal() -> void:
	_flash = 1.0
	if is_instance_valid(_add_layer):
		_add_layer.queue_redraw()


func _process(delta: float) -> void:
	if not visible or not _animating:
		set_process(false)
		return
	var dt: float = minf(delta, 0.05)
	_time += dt
	var rot_spd: float = 0.09 if Settings.reduce_shake else 0.19
	_angle = fmod(_angle + dt * rot_spd, TAU)
	if _flash > 0.001:
		_flash = maxf(0.0, _flash - dt * 2.2)
	_step_motes(dt)
	if is_instance_valid(_add_layer):
		_add_layer.queue_redraw()


func _draw() -> void:
	var sz: Vector2 = size
	if sz.x <= 2.0 or sz.y <= 2.0:
		return
	if ROOM_TEX != null:
		var tsz: Vector2 = ROOM_TEX.get_size()
		var scale_f: float = maxf(sz.x / maxf(tsz.x, 1.0), sz.y / maxf(tsz.y, 1.0))
		var src_sz: Vector2 = sz / scale_f
		var src_pos: Vector2 = (tsz - src_sz) * 0.5
		draw_texture_rect_region(ROOM_TEX, Rect2(Vector2.ZERO, sz), Rect2(src_pos, src_sz))
	draw_rect(Rect2(Vector2.ZERO, sz), _mood_tint(), true)
	if _vignette_tex != null:
		draw_texture_rect(_vignette_tex, Rect2(Vector2.ZERO, sz), false)


func _mood_tint() -> Color:
	var phase: String = GameData.day_phase
	if _kind == "star":
		if phase == "day":
			return Color(0.11, 0.06, 0.24, 0.42)
		if phase == "evening":
			return Color(0.13, 0.05, 0.22, 0.48)
		return Color(0.06, 0.03, 0.16, 0.54)
	if phase == "day":
		return Color(0.09, 0.06, 0.18, 0.30)
	if phase == "evening":
		return Color(0.14, 0.06, 0.14, 0.36)
	return Color(0.05, 0.03, 0.12, 0.44)


func _build_additive_stage() -> void:
	var add_mat := CanvasItemMaterial.new()
	add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD

	_add_layer = _PortalGlowCanvas.new()
	_add_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_add_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_add_layer.material = add_mat
	(_add_layer as _PortalGlowCanvas).draw_cb = _draw_additive
	add_child(_add_layer)


func _on_resized() -> void:
	queue_redraw()
	if is_instance_valid(_add_layer):
		_add_layer.queue_redraw()


func _portal_center() -> Vector2:
	return Vector2(size.x * _center_ratio.x, size.y * _center_ratio.y)


func _rune_diameter() -> float:
	var min_d: float = minf(size.x * 0.62, size.y * 0.84)
	return clampf(min_d, 200.0, 440.0 if not _compact else 290.0)


func _draw_additive(canvas: Control) -> void:
	var sz: Vector2 = canvas.size
	if sz.x <= 2.0 or sz.y <= 2.0 or _bloom_tex == null:
		return
	var ctr: Vector2 = _portal_center()
	var d: float = _rune_diameter()
	var pulse: float = 1.0 + 0.045 * sin(_time * 2.6) + 0.22 * _flash
	var is_star: bool = _kind == "star"
	var aura_col: Color = COL_STAR_AURA if is_star else COL_NORMAL_AURA
	var core_col: Color = COL_STAR_CORE if is_star else COL_NORMAL_CORE

	var r_outer: float = d * 0.66 * pulse
	canvas.draw_texture_rect(
		_bloom_tex,
		Rect2(ctr - Vector2(r_outer, r_outer), Vector2(r_outer * 2.0, r_outer * 2.0)),
		false,
		Color(aura_col.r, aura_col.g, aura_col.b, 0.58 + 0.28 * _flash)
	)
	var r_inner: float = d * 0.34 * pulse
	canvas.draw_texture_rect(
		_bloom_tex,
		Rect2(ctr - Vector2(r_inner, r_inner), Vector2(r_inner * 2.0, r_inner * 2.0)),
		false,
		Color(core_col.r, core_col.g, core_col.b, 0.72 + 0.24 * _flash)
	)
	var r_pin: float = d * 0.14 * pulse
	canvas.draw_texture_rect(
		_bloom_tex,
		Rect2(ctr - Vector2(r_pin, r_pin), Vector2(r_pin * 2.0, r_pin * 2.0)),
		false,
		Color(1.0, 0.98, 0.92, 0.78)
	)

	if RUNE_TEX != null:
		# Soft vertical portal shimmer column rising from the runes (R02 living portal)
		var col_w: float = d * 0.42
		var col_h: float = d * 0.56
		var beam_c: Color = aura_col.lerp(core_col, 0.45)
		beam_c.a = (0.14 + 0.04 * sin(_time * 2.1) + 0.16 * _flash)
		canvas.draw_texture_rect(
			_bloom_tex,
			Rect2(ctr.x - col_w * 0.5, ctr.y - col_h * 0.92, col_w, col_h),
			false, beam_c
		)
		# Swirling energy vortex arcs inside the portal
		var v_r: float = d * 0.28 * pulse
		var sw1: Color = core_col.lerp(Color.WHITE, 0.35)
		sw1.a = 0.42 + 0.18 * _flash
		var a1: float = _angle * 2.1
		canvas.draw_arc(ctr, v_r, a1, a1 + 2.3, 28, sw1, 3.2, true)
		var sw2: Color = aura_col.lerp(Color.WHITE, 0.25)
		sw2.a = 0.34 + 0.16 * _flash
		canvas.draw_arc(ctr, v_r * 0.72, -a1 + 1.0, -a1 + 3.5, 24, sw2, 2.6, true)

		var r1: float = d * 0.5
		var col1: Color = Color("#e8b8ff", 0.92) if is_star else Color("#ffe082", 0.90)
		canvas.draw_set_transform(ctr, _angle, Vector2.ONE)
		canvas.draw_texture_rect(RUNE_TEX, Rect2(-r1, -r1, d, d), false, col1)

		var d2: float = d * 0.68
		var r2: float = d2 * 0.5
		var col2: Color = Color("#a855f7", 0.46) if is_star else Color("#fb923c", 0.38)
		canvas.draw_set_transform(ctr, -_angle * 0.62 + 0.4, Vector2.ONE)
		canvas.draw_texture_rect(RUNE_TEX, Rect2(-r2, -r2, d2, d2), false, col2)
		canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	var r_span: float = d * 0.46
	for i in range(_mote_count):
		var norm: Vector2 = _m_pos[i]
		var px: float = ctr.x + (norm.x + sin(_time * 1.4 + _m_phase[i]) * 0.12) * r_span
		var py: float = ctr.y + norm.y * r_span
		var edge_a: float = clampf(1.0 - absf(norm.y), 0.0, 1.0)
		var tw: float = 0.55 + 0.45 * sin(_time * 3.8 + _m_phase[i])
		var col: Color = core_col.lerp(Color.WHITE, 0.35)
		col.a = edge_a * tw * 0.82
		canvas.draw_circle(Vector2(px, py), _m_size[i], col)


func _init_motes() -> void:
	_m_pos.resize(MOTE_POOL)
	_m_spd.resize(MOTE_POOL)
	_m_phase.resize(MOTE_POOL)
	_m_size.resize(MOTE_POOL)
	var rng := RandomNumberGenerator.new()
	rng.seed = 42071
	for i in range(MOTE_POOL):
		_m_pos[i] = Vector2(rng.randf_range(-0.92, 0.92), rng.randf_range(-0.95, 0.95))
		_m_spd[i] = rng.randf_range(0.14, 0.34)
		_m_phase[i] = rng.randf_range(0.0, TAU)
		_m_size[i] = rng.randf_range(1.8, 4.2)
	_refresh_mote_budget()


func _refresh_mote_budget() -> void:
	_mote_count = clampi(GraphicsQuality.particle_count(BASE_MOTES), 0, MOTE_POOL)


func _step_motes(dt: float) -> void:
	var spd_mul: float = 0.5 if Settings.reduce_shake else 1.0
	for i in range(_mote_count):
		var p: Vector2 = _m_pos[i]
		p.y -= _m_spd[i] * spd_mul * dt
		if p.y < -1.0:
			p.y = 1.0
		_m_pos[i] = p


func _make_radial_bloom() -> GradientTexture2D:
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.28, 0.60, 1.0])
	grad.colors = PackedColorArray([
		Color(1, 1, 1, 1.0), Color(1, 1, 1, 0.54), Color(1, 1, 1, 0.14), Color(1, 1, 1, 0.0),
	])
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.width = 128
	tex.height = 128
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	return tex


func _make_bottom_vignette() -> GradientTexture2D:
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.52, 0.82, 1.0])
	grad.colors = PackedColorArray([
		Color(0.04, 0.02, 0.10, 0.30),
		Color(0.04, 0.02, 0.10, 0.04),
		Color(0.04, 0.02, 0.10, 0.42),
		Color(0.03, 0.01, 0.08, 0.78),
	])
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.width = 16
	tex.height = 128
	tex.fill = GradientTexture2D.FILL_LINEAR
	tex.fill_from = Vector2(0.5, 0.0)
	tex.fill_to = Vector2(0.5, 1.0)
	return tex


class _PortalGlowCanvas extends Control:
	var draw_cb: Callable

	func _draw() -> void:
		if draw_cb.is_valid():
			draw_cb.call(self)
