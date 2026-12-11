class_name HeroPedestal
extends Control
## R07 glowing round magic pedestal and warm overhead light beam behind the HeroPanel pet model.

var _rar_color: Color = Color("#f4c96b")
var _night: bool = true


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_night = GameData.night_mode
	if not GameData.night_mode_changed.is_connected(_on_night_changed):
		GameData.night_mode_changed.connect(_on_night_changed)


func _exit_tree() -> void:
	if GameData.night_mode_changed.is_connected(_on_night_changed):
		GameData.night_mode_changed.disconnect(_on_night_changed)


func set_rarity(rar: int) -> void:
	_rar_color = UiTokens.rarity_color(rar)
	queue_redraw()


func _on_night_changed(is_night: bool) -> void:
	_night = is_night
	queue_redraw()


func _draw() -> void:
	var w: float = size.x
	var h: float = size.y
	if w < 20.0 or h < 20.0:
		return
	var cx: float = w * 0.5
	var beam_a: float = 0.14 if _night else 0.18
	var beam_col := Color(1.0, 0.90, 0.62, beam_a)
	var beam := PackedVector2Array([
		Vector2(cx - w * 0.22, 0.0), Vector2(cx + w * 0.22, 0.0),
		Vector2(cx + w * 0.44, h * 0.86), Vector2(cx - w * 0.44, h * 0.86),
	])
	draw_colored_polygon(beam, beam_col)
	var inner_beam := PackedVector2Array([
		Vector2(cx - w * 0.11, 0.0), Vector2(cx + w * 0.11, 0.0),
		Vector2(cx + w * 0.26, h * 0.82), Vector2(cx - w * 0.26, h * 0.82),
	])
	draw_colored_polygon(inner_beam, Color(1.0, 0.96, 0.80, beam_a * 0.9))

	var base_y: float = h * 0.83
	var rx: float = minf(w * 0.40, 132.0)
	var ry: float = rx * 0.26
	_draw_ellipse(Vector2(cx, base_y + 8.0), rx * 1.12, ry * 1.18,
		Color(_rar_color.r, _rar_color.g, _rar_color.b, 0.22 if _night else 0.18))
	_draw_ellipse(Vector2(cx, base_y + 7.0), rx * 1.02, ry * 1.02,
		Color("#4a3320") if _night else Color("#7d5b3a"))
	_draw_ellipse(Vector2(cx, base_y), rx, ry,
		Color("#7c5938") if _night else Color("#b68d5c"))
	_draw_ellipse(Vector2(cx, base_y), rx * 0.86, ry * 0.82,
		Color("#3b2852") if _night else Color("#fff0cc"))
	_draw_ellipse_ring(Vector2(cx, base_y), rx, ry, Color("#f6cd6d"), 3.0)
	_draw_ellipse_ring(Vector2(cx, base_y), rx * 0.72, ry * 0.68,
		Color(_rar_color.r, _rar_color.g, _rar_color.b, 0.75), 2.0)
	_draw_ellipse(Vector2(cx, base_y), rx * 0.50, ry * 0.46,
		Color(1.0, 0.94, 0.70, 0.26))

	var sparks: Array[Vector2] = [
		Vector2(cx - rx * 0.82, h * 0.28), Vector2(cx + rx * 0.78, h * 0.24),
		Vector2(cx - rx * 0.68, h * 0.56), Vector2(cx + rx * 0.72, h * 0.52),
	]
	for sp: Vector2 in sparks:
		var sr: float = 4.2
		var star_pts := PackedVector2Array([
			sp + Vector2(0, -sr), sp + Vector2(sr * 0.35, -sr * 0.35),
			sp + Vector2(sr, 0), sp + Vector2(sr * 0.35, sr * 0.35),
			sp + Vector2(0, sr), sp + Vector2(-sr * 0.35, sr * 0.35),
			sp + Vector2(-sr, 0), sp + Vector2(-sr * 0.35, -sr * 0.35),
		])
		draw_colored_polygon(star_pts, Color(1.0, 0.94, 0.68, 0.65))


func _draw_ellipse(center: Vector2, rx: float, ry: float, col: Color) -> void:
	var pts := PackedVector2Array()
	var steps: int = 36
	for i: int in range(steps):
		var a: float = TAU * float(i) / float(steps)
		pts.append(center + Vector2(cos(a) * rx, sin(a) * ry))
	draw_colored_polygon(pts, col)


func _draw_ellipse_ring(center: Vector2, rx: float, ry: float, col: Color, width: float) -> void:
	var pts := PackedVector2Array()
	var steps: int = 36
	for i: int in range(steps + 1):
		var a: float = TAU * float(i) / float(steps)
		pts.append(center + Vector2(cos(a) * rx, sin(a) * ry))
	draw_polyline(pts, col, width, true)
