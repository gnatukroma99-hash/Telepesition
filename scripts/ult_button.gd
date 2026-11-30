class_name UltButton
extends Button
## Supreme Legend ultimate button: round portrait crop, radial energy gauge, ready pulse.

const RING_SEGS: int = 48
const PORTRAIT_R: float = 34.0
const RING_R: float = 39.5
const CENTER_Y: float = 47.0

var ratio: float = 0.0
var ready_state: bool = false
var accent_col: Color = Color("#f59e0b")
var portrait_tex: Texture2D = null

var _art_path: String = ""
var _pulse_t: float = 0.0
var _name_lbl: Label = null
var _badge_lbl: Label = null
var _card_sb: StyleBoxFlat = null
var _pill_sb: StyleBoxFlat = null


func _ready() -> void:
	custom_minimum_size = Vector2(160.0, 122.0)
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	focus_mode = Control.FOCUS_NONE
	var empty := StyleBoxEmpty.new()
	for st: String in ["normal", "hover", "pressed", "disabled", "focus"]:
		add_theme_stylebox_override(st, empty)
	for ck: String in [
		"font_color", "font_hover_color", "font_pressed_color",
		"font_disabled_color", "font_focus_color"
	]:
		add_theme_color_override(ck, Color(0.0, 0.0, 0.0, 0.0))
	_card_sb = StyleBoxFlat.new()
	_card_sb.set_corner_radius_all(16)
	_card_sb.set_border_width_all(2)
	_pill_sb = StyleBoxFlat.new()
	_pill_sb.set_corner_radius_all(8)
	_pill_sb.set_border_width_all(1)
	_badge_lbl = _mk_lbl(11, Control.PRESET_TOP_WIDE, 73.0, 91.0)
	_name_lbl = _mk_lbl(12, Control.PRESET_BOTTOM_WIDE, -31.0, -2.0)
	_name_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_name_lbl.offset_left = 6.0
	_name_lbl.offset_right = -6.0
	_name_lbl.add_theme_constant_override("line_spacing", -2)


func _process(delta: float) -> void:
	if visible and ready_state and not disabled:
		_pulse_t += delta
		queue_redraw()


func update_state(
	art_path: String, ult_name: String, p_ratio: float, is_ready: bool, col: Color
) -> void:
	ratio = clampf(p_ratio, 0.0, 1.0)
	ready_state = is_ready
	accent_col = col
	text = ult_name
	if art_path != _art_path:
		_art_path = art_path
		portrait_tex = (
			load(art_path) if (art_path != "" and ResourceLoader.exists(art_path)) else null
		)
	if _name_lbl != null:
		_name_lbl.text = ult_name
		_name_lbl.add_theme_color_override(
			"font_color", Color("#ffe57f") if ready_state else Color("#cbd5e1")
		)
	if _badge_lbl != null:
		_badge_lbl.text = "Q" if ready_state else "%d%%" % int(round(ratio * 100.0))
		_badge_lbl.add_theme_color_override(
			"font_color", Color("#ffd23f") if ready_state else Color("#e2e8f0")
		)
	queue_redraw()


func _draw() -> void:
	var pulse: float = (0.5 + 0.5 * sin(_pulse_t * 5.0)) if (ready_state and not disabled) else 0.0
	var hov: float = 0.08 if (is_hovered() and not disabled) else 0.0
	_card_sb.bg_color = Color(0.11 + hov, 0.07 + hov, 0.21 + hov, 0.90)
	_card_sb.border_color = (
		accent_col.lerp(Color("#ffd23f"), 0.35 + pulse * 0.35)
		if ready_state else Color(0.42, 0.32, 0.65, 0.60)
	)
	draw_style_box(_card_sb, Rect2(Vector2.ZERO, size))
	var c := Vector2(size.x * 0.5, CENTER_Y)
	if ready_state and not disabled:
		var g1 := Color(accent_col.r, accent_col.g, accent_col.b, 0.22 + pulse * 0.28)
		var g2 := Color(1.0, 0.9, 0.45, 0.4 + pulse * 0.4)
		draw_arc(c, RING_R + 4.0 + pulse * 3.0, 0.0, TAU, RING_SEGS, g1, 5.5, true)
		draw_arc(c, RING_R + 2.0, 0.0, TAU, RING_SEGS, g2, 2.0, true)
	draw_circle(c, PORTRAIT_R + 1.0, Color(0.07, 0.04, 0.14, 1.0))
	if portrait_tex != null:
		var pts := PackedVector2Array()
		var uvs := PackedVector2Array()
		pts.resize(RING_SEGS)
		uvs.resize(RING_SEGS)
		for i in RING_SEGS:
			var a: float = TAU * float(i) / float(RING_SEGS)
			var ca: float = cos(a)
			var sa: float = sin(a)
			pts[i] = c + Vector2(ca, sa) * PORTRAIT_R
			uvs[i] = Vector2(0.5 + ca * 0.33, 0.34 + sa * 0.33)
		var tint: Color = Color.WHITE if ready_state else Color(0.62, 0.58, 0.72, 1.0)
		draw_polygon(pts, PackedColorArray([tint]), uvs, portrait_tex)
	else:
		draw_circle(c, PORTRAIT_R, accent_col.darkened(0.45))
	draw_arc(c, PORTRAIT_R, 0.0, TAU, RING_SEGS, Color(0.14, 0.09, 0.26, 0.95), 2.5, true)
	draw_arc(c, RING_R, 0.0, TAU, RING_SEGS, Color(0.08, 0.05, 0.16, 0.92), 6.0, true)
	if ratio > 0.005:
		var end_a: float = -PI * 0.5 + TAU * ratio
		var segs: int = maxi(8, int(float(RING_SEGS) * ratio))
		var col: Color = accent_col.lerp(Color("#ffd23f"), 0.35) if ready_state else accent_col
		draw_arc(c, RING_R, -PI * 0.5, end_a, segs, col, 5.5, true)
		draw_arc(c, RING_R, -PI * 0.5, end_a, segs, col.lightened(0.45), 2.0, true)
		draw_circle(c + Vector2(cos(end_a), sin(end_a)) * RING_R, 3.2, Color.WHITE)
	if ready_state and not disabled:
		for k in 4:
			var sa: float = _pulse_t * 1.4 + float(k) * PI * 0.5
			var sp: Vector2 = c + Vector2(cos(sa), sin(sa)) * (RING_R + 2.5)
			draw_circle(sp, 2.4 + pulse * 1.1, Color(1.0, 0.95, 0.75, 0.85))
	_pill_sb.bg_color = Color(0.12, 0.07, 0.24, 0.96)
	_pill_sb.border_color = Color("#ffd23f") if ready_state else Color(0.5, 0.4, 0.75, 0.8)
	draw_style_box(_pill_sb, Rect2(c.x - 22.0, 74.0, 44.0, 17.0))


func _mk_lbl(sz: int, preset: Control.LayoutPreset, top: float, bot: float) -> Label:
	var l := Label.new()
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.set_anchors_preset(preset)
	l.offset_top = top
	l.offset_bottom = bot
	l.add_theme_font_size_override("font_size", sz)
	l.add_theme_color_override("font_outline_color", Color("#120822"))
	l.add_theme_constant_override("outline_size", 3)
	add_child(l)
	return l
