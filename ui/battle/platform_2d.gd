class_name Platform2D
extends Control
## 2D battle stage backdrop and fighter ellipses with soft layered shadows.
## Recomputes cleanly on stage resize and night/day theme toggles; zero per-frame allocation.

const ELLIPSE_SEGS: int = 36

var _pl_foot: Vector2 = Vector2(220.0, 260.0)
var _en_foot: Vector2 = Vector2(720.0, 170.0)
var _pl_scale: float = 1.0
var _en_scale: float = 0.88
var _pl_el: int = -1
var _en_el: int = -1


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if not GameData.night_mode_changed.is_connected(_on_night_changed):
		GameData.night_mode_changed.connect(_on_night_changed)


func _exit_tree() -> void:
	if GameData.night_mode_changed.is_connected(_on_night_changed):
		GameData.night_mode_changed.disconnect(_on_night_changed)


func set_platforms(
	pl_foot: Vector2,
	en_foot: Vector2,
	pl_scale: float,
	en_scale: float
) -> void:
	_pl_foot = pl_foot
	_en_foot = en_foot
	_pl_scale = pl_scale
	_en_scale = en_scale
	queue_redraw()


func set_elements(pl_el: int, en_el: int) -> void:
	if _pl_el == pl_el and _en_el == en_el:
		return
	_pl_el = pl_el
	_en_el = en_el
	queue_redraw()


func _on_night_changed(_is_night: bool) -> void:
	queue_redraw()


func _draw() -> void:
	var w: float = size.x
	var h: float = size.y
	if w <= 1.0 or h <= 1.0:
		return
	var night: bool = GameData.night_mode
	var bg_top: Color = Color("#1c1138") if night else Color("#cde9ff")
	var bg_bot: Color = Color("#2e1c57") if night else Color("#e6f6dd")
	var floor_col: Color = Color("#241545") if night else Color("#d9edd4")
	var horizon_col: Color = (
		Color(0.56, 0.42, 0.86, 0.25) if night else Color(0.45, 0.36, 0.68, 0.18)
	)
	var horizon_y: float = h * 0.44

	# Soft two-tone backdrop with subtle arena horizon
	var top_pts := PackedVector2Array([
		Vector2(0.0, 0.0), Vector2(w, 0.0), Vector2(w, horizon_y), Vector2(0.0, horizon_y),
	])
	var top_cols := PackedColorArray([bg_top, bg_top, bg_bot, bg_bot])
	draw_polygon(top_pts, top_cols)

	var bot_pts := PackedVector2Array([
		Vector2(0.0, horizon_y), Vector2(w, horizon_y), Vector2(w, h), Vector2(0.0, h),
	])
	var bot_cols := PackedColorArray([bg_bot, bg_bot, floor_col, floor_col])
	draw_polygon(bot_pts, bot_cols)
	draw_line(Vector2(0.0, horizon_y), Vector2(w, horizon_y), horizon_col, 2.0, true)

	# Enemy platform (upper-right, slightly smaller for depth)
	_draw_platform(_en_foot, Vector2(76.0, 20.0) * _en_scale, _en_el, night)
	# Player platform (lower-left, foreground)
	_draw_platform(_pl_foot, Vector2(92.0, 24.0) * _pl_scale, _pl_el, night)


func _draw_platform(center: Vector2, radii: Vector2, el: int, night: bool) -> void:
	var accent: Color = (
		UiTokens.element_color(el) if el >= 0 else UiTokens.col("border_strong", night)
	)
	# Layered soft outer shadow
	var sh_base: Color = Color(0.04, 0.02, 0.10, 1.0) if night else Color(0.16, 0.10, 0.28, 1.0)
	_fill_ellipse(
		center + Vector2(0.0, radii.y * 0.30), radii * Vector2(1.18, 1.24),
		Color(sh_base.r, sh_base.g, sh_base.b, 0.12 if night else 0.08)
	)
	_fill_ellipse(
		center + Vector2(0.0, radii.y * 0.18), radii * Vector2(1.06, 1.08),
		Color(sh_base.r, sh_base.g, sh_base.b, 0.26 if night else 0.16)
	)
	# Outer rim
	var rim_col: Color = (
		Color("#3a2869").lerp(accent, 0.35) if night else Color("#cbbce8").lerp(accent, 0.26)
	)
	_fill_ellipse(center, radii, rim_col)
	# Inner deck surface
	var deck_col: Color = (
		Color("#2a1b4f").lerp(accent, 0.16) if night else Color("#f4effc").lerp(accent, 0.10)
	)
	_fill_ellipse(center - Vector2(0.0, 2.0), radii * Vector2(0.90, 0.84), deck_col)
	# Soft inner highlight ring
	var hi_col: Color = Color(accent.r, accent.g, accent.b, 0.45 if night else 0.38)
	_stroke_ellipse(center - Vector2(0.0, 2.0), radii * Vector2(0.90, 0.84), hi_col, 2.0)


func _fill_ellipse(center: Vector2, radii: Vector2, col: Color) -> void:
	var pts := PackedVector2Array()
	pts.resize(ELLIPSE_SEGS)
	for i in range(ELLIPSE_SEGS):
		var a: float = TAU * float(i) / float(ELLIPSE_SEGS)
		pts[i] = center + Vector2(cos(a) * radii.x, sin(a) * radii.y)
	draw_colored_polygon(pts, col)


func _stroke_ellipse(center: Vector2, radii: Vector2, col: Color, width: float) -> void:
	var pts := PackedVector2Array()
	pts.resize(ELLIPSE_SEGS + 1)
	for i in range(ELLIPSE_SEGS + 1):
		var a: float = TAU * float(i % ELLIPSE_SEGS) / float(ELLIPSE_SEGS)
		pts[i] = center + Vector2(cos(a) * radii.x, sin(a) * radii.y)
	draw_polyline(pts, col, width, true)
