class_name ValleyBackdrop
extends Control
## Pannable painted Valley backdrop (day / evening / night / winter) mounted in Main.backdrop_slot.
## Draws the plate at ValleyRules.cover_rect(size, pan), evening sunset warmth, twinkling night
## window/lantern halos, and pooled falling snow in winter. Zero per-frame allocations.

const SNOW_BASE: int = 30
const SNOW_POOL: int = 44
const STAR_COUNT: int = 18

var _plate_tex: Texture2D
var _plate_path: String = ""
var _variant: String = "day"
var _day_phase: String = "day"
var _pan: Vector2 = Vector2.ZERO
var _time: float = 0.0
var _animating: bool = false
var _snow_count: int = 0

var _bloom_tex: GradientTexture2D
var _evening_grad: GradientTexture2D
var _snow_pos: PackedVector2Array = PackedVector2Array()
var _snow_spd: PackedFloat32Array = PackedFloat32Array()
var _snow_phase: PackedFloat32Array = PackedFloat32Array()
var _snow_rad: PackedFloat32Array = PackedFloat32Array()
var _star_uv: PackedVector2Array = PackedVector2Array()
var _star_phase: PackedFloat32Array = PackedFloat32Array()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	_bloom_tex = _build_radial_bloom()
	_evening_grad = _build_evening_grad()
	_init_particles()
	set_process(false)


func set_pan(pan: Vector2) -> void:
	var clamped: Vector2 = pan.clamp(-Vector2.ONE, Vector2.ONE)
	if clamped.is_equal_approx(_pan):
		return
	_pan = clamped
	queue_redraw()


func get_pan() -> Vector2:
	return _pan


func set_atmosphere(night: bool, month: int, phase: String) -> void:
	var next_var: String = ValleyRules.variant(night, month)
	var next_path: String = ValleyRules.plate_path(night, month)
	_variant = next_var
	_day_phase = phase
	if next_path != _plate_path:
		_plate_path = next_path
		_plate_tex = load(next_path) as Texture2D
	_refresh_snow_budget()
	_sync_process()
	queue_redraw()


func set_animating(on: bool) -> void:
	_animating = on
	_refresh_snow_budget()
	_sync_process()
	if on:
		queue_redraw()


func current_cover_rect() -> Rect2:
	return ValleyRules.cover_rect(size, _pan)


func _sync_process() -> void:
	var need: bool = _animating and visible and (_variant == "night" or _variant == "winter")
	set_process(need)


func _process(delta: float) -> void:
	if not visible or not _animating:
		set_process(false)
		return
	var dt: float = minf(delta, 0.05)
	_time += dt
	if _variant == "winter":
		_step_snow(dt)
	queue_redraw()


func _draw() -> void:
	var rect: Rect2 = current_cover_rect()
	if rect.size.x <= 2.0 or rect.size.y <= 2.0:
		return
	if _plate_tex != null:
		draw_texture_rect(_plate_tex, rect, false)

	if _day_phase == "evening" and _variant != "night":
		draw_rect(Rect2(Vector2.ZERO, size), Color(1.0, 0.56, 0.24, 0.22), true)
		if _evening_grad != null:
			draw_texture_rect(_evening_grad, Rect2(Vector2.ZERO, size), false)

	if _variant == "night":
		_draw_night_lights(rect)
	elif _variant == "winter":
		_draw_snow()


func _draw_night_lights(rect: Rect2) -> void:
	if _bloom_tex == null:
		return
	var base_r: float = rect.size.x * 0.026
	for i in range(ValleyRules.NIGHT_LIGHTS.size()):
		var uv: Vector2 = ValleyRules.NIGHT_LIGHTS[i]
		var pos: Vector2 = rect.position + uv * rect.size
		var tw: float = 0.68 + 0.32 * sin(_time * (2.1 + float(i % 4) * 0.45) + float(i) * 1.7)
		var rad: float = base_r * (0.85 + 0.35 * tw)
		var is_portal: bool = i == 0
		var col: Color = (
			Color(0.95, 0.55, 1.0, 0.44 * tw) if is_portal
			else Color(1.0, 0.84, 0.44, 0.42 * tw)
		)
		draw_texture_rect(
			_bloom_tex, Rect2(pos - Vector2(rad, rad), Vector2(rad * 2.0, rad * 2.0)), false, col
		)

	for k in range(STAR_COUNT):
		var suv: Vector2 = _star_uv[k]
		var sp: Vector2 = rect.position + suv * rect.size
		var a: float = 0.28 + 0.58 * absf(sin(_time * 1.6 + _star_phase[k]))
		var sr: float = 1.6 + 1.2 * a
		draw_circle(sp, sr, Color(1.0, 0.96, 0.82, a))


func _draw_snow() -> void:
	var sz: Vector2 = size
	for i in range(_snow_count):
		var p: Vector2 = _snow_pos[i]
		var sway: float = sin(_time * 1.5 + _snow_phase[i]) * 14.0
		var px: float = fposmod(p.x * sz.x + sway, sz.x)
		var py: float = p.y * sz.y
		draw_circle(Vector2(px, py), _snow_rad[i], Color(1.0, 1.0, 1.0, 0.78))


func _step_snow(dt: float) -> void:
	var mul: float = 0.5 if Settings.reduce_shake else 1.0
	for i in range(_snow_count):
		var p: Vector2 = _snow_pos[i]
		p.y += _snow_spd[i] * mul * dt
		if p.y > 1.04:
			p.y = -0.04
			p.x = fposmod(p.x + 0.173, 1.0)
		_snow_pos[i] = p


func _init_particles() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 90311
	_snow_pos.resize(SNOW_POOL)
	_snow_spd.resize(SNOW_POOL)
	_snow_phase.resize(SNOW_POOL)
	_snow_rad.resize(SNOW_POOL)
	for i in range(SNOW_POOL):
		_snow_pos[i] = Vector2(rng.randf(), rng.randf())
		_snow_spd[i] = rng.randf_range(0.055, 0.125)
		_snow_phase[i] = rng.randf_range(0.0, TAU)
		_snow_rad[i] = rng.randf_range(2.0, 4.4)

	_star_uv.resize(STAR_COUNT)
	_star_phase.resize(STAR_COUNT)
	for k in range(STAR_COUNT):
		_star_uv[k] = Vector2(rng.randf_range(0.04, 0.96), rng.randf_range(0.03, 0.24))
		_star_phase[k] = rng.randf_range(0.0, TAU)
	_refresh_snow_budget()


func _refresh_snow_budget() -> void:
	_snow_count = clampi(GraphicsQuality.particle_count(SNOW_BASE), 0, SNOW_POOL)


func _build_radial_bloom() -> GradientTexture2D:
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.35, 1.0])
	grad.colors = PackedColorArray([
		Color(1, 1, 1, 1.0), Color(1, 1, 1, 0.40), Color(1, 1, 1, 0.0),
	])
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.width = 64
	tex.height = 64
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	return tex


func _build_evening_grad() -> GradientTexture2D:
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	grad.colors = PackedColorArray([
		Color(0.32, 0.14, 0.46, 0.26),
		Color(0.96, 0.46, 0.18, 0.14),
		Color(0.24, 0.08, 0.26, 0.22),
	])
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.width = 16
	tex.height = 64
	tex.fill = GradientTexture2D.FILL_LINEAR
	tex.fill_from = Vector2(0.5, 0.0)
	tex.fill_to = Vector2(0.5, 1.0)
	return tex
