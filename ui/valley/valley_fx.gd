class_name ValleyFx
extends Control
## Lightweight ambient/interaction VFX overlay for the Valley screen:
## rising golden sparkles on the idle chest when loot is waiting, warm press/hover highlight
## glow on buildings, and a gentle ripple when the Arena (AFK-4) is tapped. Zero per-frame allocs.

const SPARK_POOL: int = 10

var _chest_rect: Rect2 = Rect2()
var _chest_has_loot: bool = false
var _glow_rect: Rect2 = Rect2()
var _glow_alpha: float = 0.0
var _arena_rect: Rect2 = Rect2()
var _arena_wobble: float = 0.0
var _time: float = 0.0

var _bloom_tex: GradientTexture2D
var _sp_x: PackedFloat32Array = PackedFloat32Array()
var _sp_y: PackedFloat32Array = PackedFloat32Array()
var _sp_spd: PackedFloat32Array = PackedFloat32Array()
var _sp_sz: PackedFloat32Array = PackedFloat32Array()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bloom_tex = _build_bloom()
	var rng := RandomNumberGenerator.new()
	rng.seed = 77123
	_sp_x.resize(SPARK_POOL)
	_sp_y.resize(SPARK_POOL)
	_sp_spd.resize(SPARK_POOL)
	_sp_sz.resize(SPARK_POOL)
	for i in range(SPARK_POOL):
		_sp_x[i] = rng.randf_range(-0.36, 0.36)
		_sp_y[i] = rng.randf()
		_sp_spd[i] = rng.randf_range(0.32, 0.62)
		_sp_sz[i] = rng.randf_range(2.2, 4.4)


func set_chest_state(rect: Rect2, has_loot: bool) -> void:
	_chest_rect = rect
	_chest_has_loot = has_loot


func flash_building(rect: Rect2) -> void:
	_glow_rect = rect
	_glow_alpha = 1.0
	queue_redraw()


func trigger_arena_wobble(rect: Rect2) -> void:
	_arena_rect = rect
	_arena_wobble = 1.0
	queue_redraw()


func get_arena_wobble() -> float:
	return _arena_wobble


func step(dt: float) -> void:
	_time += dt
	var dirty: bool = false
	if _glow_alpha > 0.005:
		_glow_alpha = maxf(0.0, _glow_alpha - dt * 3.8)
		dirty = true
	if _arena_wobble > 0.005:
		_arena_wobble = maxf(0.0, _arena_wobble - dt * 2.4)
		dirty = true
	if _chest_has_loot and _chest_rect.size.x > 4.0:
		var count: int = mini(SPARK_POOL, GraphicsQuality.particle_count(8))
		for i in range(count):
			var y: float = _sp_y[i] + _sp_spd[i] * dt
			if y > 1.0:
				y -= 1.0
			_sp_y[i] = y
		dirty = true
	if dirty:
		queue_redraw()


func _draw() -> void:
	if _glow_alpha > 0.01 and _bloom_tex != null and _glow_rect.size.x > 4.0:
		var c: Vector2 = _glow_rect.get_center()
		var rad: float = maxf(_glow_rect.size.x, _glow_rect.size.y) * 0.62
		draw_texture_rect(
			_bloom_tex, Rect2(c - Vector2(rad, rad), Vector2(rad * 2.0, rad * 2.0)),
			false, Color(1.0, 0.88, 0.45, _glow_alpha * 0.55)
		)

	if _arena_wobble > 0.01 and _arena_rect.size.x > 4.0:
		var ac: Vector2 = _arena_rect.get_center()
		var base_r: float = minf(_arena_rect.size.x, _arena_rect.size.y) * 0.44
		var r_exp: float = base_r * (1.0 + (1.0 - _arena_wobble) * 0.35)
		var ring_c := Color(1.0, 0.90, 0.55, _arena_wobble * 0.72)
		draw_arc(ac, r_exp, 0.0, TAU, 32, ring_c, 3.0, true)

	if _chest_has_loot and _chest_rect.size.x > 4.0:
		var ctr: Vector2 = _chest_rect.get_center()
		var cw: float = _chest_rect.size.x
		var ch: float = _chest_rect.size.y
		var count: int = mini(SPARK_POOL, GraphicsQuality.particle_count(8))
		for i in range(count):
			var u: float = _sp_y[i]
			var px: float = ctr.x + (_sp_x[i] + sin(_time * 2.4 + float(i)) * 0.06) * cw
			var py: float = ctr.y + ch * 0.08 - u * ch * 0.72
			var a: float = sin(u * PI) * 0.88
			var sz: float = _sp_sz[i] * (0.65 + 0.5 * a)
			draw_circle(Vector2(px, py), sz, Color(1.0, 0.94, 0.58, a))
			draw_circle(Vector2(px, py), sz * 0.45, Color(1.0, 1.0, 1.0, a))


func _build_bloom() -> GradientTexture2D:
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.40, 1.0])
	grad.colors = PackedColorArray([
		Color(1, 1, 1, 1.0), Color(1, 1, 1, 0.35), Color(1, 1, 1, 0.0),
	])
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.width = 64
	tex.height = 64
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	return tex
