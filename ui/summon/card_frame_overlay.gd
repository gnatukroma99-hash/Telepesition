class_name SummonCardFrame
extends Control
## Ornate R04 gold + rarity frame overlay with corner gem medallions and an animated
## diagonal hologram sheen sweep for the ×1 RevealCard. Zero per-frame allocations.

const GOLD_BRIGHT: Color = Color("#ffe787")
const GOLD_RICH: Color = Color("#f5a623")
const GOLD_DEEP: Color = Color("#b86b08")

var _rarity: int = 1
var _rar_col: Color = Color("#64748b")
var _shine_t: float = 0.0
var _active: bool = false

var _sb_outer: StyleBoxFlat = StyleBoxFlat.new()
var _sb_inner: StyleBoxFlat = StyleBoxFlat.new()
var _gem_pts: PackedVector2Array = PackedVector2Array()
var _gem_line: PackedVector2Array = PackedVector2Array()
var _shine_poly: PackedVector2Array = PackedVector2Array()
var _shine_cols: PackedColorArray = PackedColorArray()
var _corner_bl: Texture2D = null
var _corner_br: Texture2D = null


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = false
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_init_buffers()
	_corner_bl = UiKit.tex("corner_bl")
	_corner_br = UiKit.tex("corner_br")
	set_process(false)


func set_rarity(rar: int, animate: bool = true) -> void:
	_rarity = clampi(rar, 1, 5)
	_rar_col = SummonCeremony.rarity_color(_rarity)
	_shine_t = 0.25 if not animate else 0.0
	_active = animate
	set_process(animate and visible)
	queue_redraw()


func set_paused(paused: bool) -> void:
	set_process(not paused and _active and visible)


func _process(delta: float) -> void:
	if not visible or not _active:
		set_process(false)
		return
	var spd: float = 0.26 if Settings.reduce_shake else 0.42
	_shine_t = fmod(_shine_t + minf(delta, 0.05) * spd, 2.2)
	queue_redraw()


func _init_buffers() -> void:
	_sb_outer.bg_color = Color(0.0, 0.0, 0.0, 0.0)
	_sb_outer.set_border_width_all(3)
	_sb_outer.set_corner_radius_all(18)
	_sb_inner.bg_color = Color(0.0, 0.0, 0.0, 0.0)
	_sb_inner.set_border_width_all(2)
	_sb_inner.set_corner_radius_all(14)
	_gem_pts.resize(4)
	_gem_line.resize(5)
	_shine_poly.resize(4)
	_shine_cols.resize(4)


func _draw() -> void:
	var inner_r := Rect2(Vector2.ZERO, size)
	if inner_r.size.x <= 24.0 or inner_r.size.y <= 24.0:
		return
	var r: Rect2 = inner_r.grow(12.0)

	# Animated diagonal hologram sheen clipped to the card bounds
	var u: float = _shine_t
	if u >= 0.0 and u <= 1.25:
		var band_w: float = r.size.x * 0.16
		var x_min: float = r.position.x + 10.0
		var x_max: float = r.end.x - 10.0
		var x0: float = lerpf(x_min, x_max - band_w, clampf(u / 1.25, 0.0, 1.0))
		var slant: float = minf(r.size.y * 0.24, x0 - x_min)
		_shine_poly[0] = Vector2(x0, r.position.y + 8.0)
		_shine_poly[1] = Vector2(minf(x_max, x0 + band_w), r.position.y + 8.0)
		_shine_poly[2] = Vector2(minf(x_max, x0 + band_w - slant), r.end.y - 8.0)
		_shine_poly[3] = Vector2(maxf(x_min, x0 - slant), r.end.y - 8.0)
		var peak_a: float = 0.14 if _rarity >= 4 else (0.10 if _rarity == 3 else 0.06)
		var hi_c: Color = GOLD_BRIGHT.lerp(_rar_col, 0.32 if _rarity >= 4 else 0.50)
		hi_c.a = peak_a
		var edge_c := Color(hi_c.r, hi_c.g, hi_c.b, peak_a * 0.28)
		_shine_cols[0] = edge_c
		_shine_cols[1] = hi_c
		_shine_cols[2] = hi_c
		_shine_cols[3] = edge_c
		draw_polygon(_shine_poly, _shine_cols)

	# Ornate double gold + rarity border trim sitting cleanly on the outer rim of RevealCard
	var trim_col: Color = GOLD_BRIGHT if _rarity >= 4 else _rar_col.lerp(GOLD_BRIGHT, 0.48)
	_sb_outer.border_color = trim_col
	draw_style_box(_sb_outer, r)

	_sb_inner.border_color = Color(
		GOLD_RICH.r, GOLD_RICH.g, GOLD_RICH.b, 0.52 if _rarity >= 4 else 0.34
	)
	draw_style_box(_sb_inner, r.grow(-4.0))

	# Top corner gem medallions + painted R16 gold corner filigree at bottom (R04 + R16)
	var gem_col: Color = _rar_col.lightened(0.32)
	var rad: float = 6.0 if _rarity >= 4 else 4.8
	var corners: Array[Vector2] = [
		r.position + Vector2(8.0, 8.0),
		Vector2(r.end.x - 8.0, r.position.y + 8.0),
	]
	for c: Vector2 in corners:
		_draw_gem(c, rad, gem_col)
	var c_sz: float = 28.0
	if _corner_bl != null:
		draw_texture_rect(_corner_bl, Rect2(r.position.x + 2.0, r.end.y - c_sz - 2.0, c_sz, c_sz), false)
	if _corner_br != null:
		draw_texture_rect(
			_corner_br, Rect2(r.end.x - c_sz - 2.0, r.end.y - c_sz - 2.0, c_sz, c_sz), false
		)


func _draw_gem(c: Vector2, rad: float, col: Color) -> void:
	_gem_pts[0] = c + Vector2(0.0, -rad)
	_gem_pts[1] = c + Vector2(rad, 0.0)
	_gem_pts[2] = c + Vector2(0.0, rad)
	_gem_pts[3] = c + Vector2(-rad, 0.0)
	for i in 4:
		_gem_line[i] = _gem_pts[i]
	_gem_line[4] = _gem_pts[0]
	draw_colored_polygon(_gem_pts, col)
	draw_polyline(_gem_line, GOLD_BRIGHT, 1.8, true)
