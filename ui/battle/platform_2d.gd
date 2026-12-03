class_name Platform2D
extends Control
## 2D battle stage elliptical platforms with soft layered shadows and element accents.
## The translucent floor veil sits over the backdrop's foreground hills.

const ELLIPSE_SEGS: int = 40

var _pl_foot: Vector2 = Vector2(220.0, 260.0)
var _en_foot: Vector2 = Vector2(720.0, 170.0)
var _pl_scale: float = 1.0
var _en_scale: float = 0.88
var _pl_el: int = -1
var _en_el: int = -1


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)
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
	# Subtle translucent arena floor veil in the lower half to ground both fighters
	var veil_top: Color = (
		Color(0.09, 0.05, 0.22, 0.0) if night else Color(0.90, 0.96, 0.99, 0.0)
	)
	var veil_bot: Color = (
		Color(0.09, 0.05, 0.22, 0.24) if night else Color(0.90, 0.96, 0.99, 0.24)
	)
	var horizon_y: float = h * 0.55
	var floor_pts := PackedVector2Array([
		Vector2(0.0, horizon_y), Vector2(w, horizon_y), Vector2(w, h), Vector2(0.0, h),
	])
	draw_polygon(floor_pts, PackedColorArray([veil_top, veil_top, veil_bot, veil_bot]))

	# Enemy platform (upper-right, slightly smaller for perspective depth)
	_draw_platform(_en_foot, Vector2(84.0, 22.0) * _en_scale, _en_el, night)
	# Player platform (lower-left, foreground)
	_draw_platform(_pl_foot, Vector2(102.0, 26.0) * _pl_scale, _pl_el, night)


func _draw_platform(center: Vector2, radii: Vector2, el: int, night: bool) -> void:
	var accent: Color = (
		UiTokens.element_color(el) if el >= 0 else UiTokens.col("border_strong", night)
	)
	# Soft feathered outer drop shadow (3 concentric passes)
	var sh_base: Color = Color(0.05, 0.02, 0.14, 1.0) if night else Color(0.14, 0.10, 0.28, 1.0)
	_fill_ellipse(
		center + Vector2(0.0, radii.y * 0.34), radii * Vector2(1.24, 1.30),
		Color(sh_base.r, sh_base.g, sh_base.b, 0.10 if night else 0.07)
	)
	_fill_ellipse(
		center + Vector2(0.0, radii.y * 0.24), radii * Vector2(1.14, 1.18),
		Color(sh_base.r, sh_base.g, sh_base.b, 0.20 if night else 0.14)
	)
	_fill_ellipse(
		center + Vector2(0.0, radii.y * 0.14), radii * Vector2(1.04, 1.06),
		Color(sh_base.r, sh_base.g, sh_base.b, 0.30 if night else 0.20)
	)
	# Outer beveled platform rim
	var rim_col: Color = (
		ColorMix.mix(Color("#3f2c73") if night else Color("#d2c4f0"), accent, 0.38 if night else 0.30)
	)
	_fill_ellipse(center + Vector2(0.0, 3.0), radii, rim_col.darkened(0.22))
	_fill_ellipse(center, radii, rim_col)
	# Inner deck surface
	var deck_col: Color = (
		ColorMix.mix(Color("#251748") if night else Color("#f8f5ff"), accent, 0.20 if night else 0.12)
	)
	_fill_ellipse(center - Vector2(0.0, 2.0), radii * Vector2(0.88, 0.82), deck_col)
	# Glowing inner element ring
	var ring_col: Color = Color(accent.r, accent.g, accent.b, 0.68 if night else 0.55)
	_stroke_ellipse(center - Vector2(0.0, 2.0), radii * Vector2(0.88, 0.82), ring_col, 2.4)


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
