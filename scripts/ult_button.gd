class_name UltButton
extends Button
## Supreme Legend ultimate button: themed CardButtonR5, round portrait crop,
## radial energy gauge, ready pulse, hotkey/percent BadgeLabel.

const RING_SEGS: int = 48
const NORMAL_SIZE: Vector2 = Vector2(236.0, 118.0)
const COMPACT_SIZE: Vector2 = Vector2(192.0, 58.0)
const NORMAL_ICON_PX: int = 76
const COMPACT_ICON_PX: int = 34
const NORMAL_PORTRAIT_R: float = 30.0
const NORMAL_RING_R: float = 35.0
const COMPACT_PORTRAIT_R: float = 15.0
const COMPACT_RING_R: float = 19.0
const CONTENT_MARGIN_LEFT: float = 12.0

var ratio: float = 0.0
var ready_state: bool = false
var accent_col: Color = Color("#f59e0b")
var portrait_tex: Texture2D = null

var _art_path: String = ""
var _pulse_t: float = 0.0
var _compact: bool = false
var _badge_lbl: Label = null
var _spacer_normal: ImageTexture = null
var _spacer_compact: ImageTexture = null


func _ready() -> void:
	theme_type_variation = &"CardButtonR5"
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	alignment = HORIZONTAL_ALIGNMENT_LEFT
	icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
	vertical_icon_alignment = VERTICAL_ALIGNMENT_CENTER
	_spacer_normal = _make_spacer(NORMAL_ICON_PX)
	_spacer_compact = _make_spacer(COMPACT_ICON_PX)

	_badge_lbl = Label.new()
	_badge_lbl.theme_type_variation = &"BadgeLabel"
	_badge_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_badge_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_badge_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	add_child(_badge_lbl)

	_apply_layout()


func _process(delta: float) -> void:
	if visible and ready_state and not disabled:
		_pulse_t += delta
		queue_redraw()


func set_compact(on: bool) -> void:
	if _compact == on:
		return
	_compact = on
	_apply_layout()
	_update_badge_text()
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
			load(art_path) as Texture2D
			if (art_path != "" and ResourceLoader.exists(art_path))
			else null
		)
	_update_badge_text()
	queue_redraw()


func _apply_layout() -> void:
	custom_minimum_size = COMPACT_SIZE if _compact else NORMAL_SIZE
	icon = _spacer_compact if _compact else _spacer_normal
	if _compact:
		autowrap_mode = TextServer.AUTOWRAP_OFF
		clip_text = true
		text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	else:
		autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		clip_text = false
		text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	_layout_badge()


func _layout_badge() -> void:
	if _badge_lbl == null:
		return
	var cx: float = _circle_center().x
	if _compact:
		_badge_lbl.position = Vector2(cx - 20.0, COMPACT_SIZE.y - 22.0)
		_badge_lbl.size = Vector2(40.0, 20.0)
	else:
		_badge_lbl.position = Vector2(cx - 26.0, NORMAL_SIZE.y - 28.0)
		_badge_lbl.size = Vector2(52.0, 22.0)


func _update_badge_text() -> void:
	if _badge_lbl == null:
		return
	var show_key: bool = not _compact and not OS.has_feature("mobile")
	if ready_state:
		_badge_lbl.text = "Q" if show_key else "100%"
	else:
		_badge_lbl.text = "%d%%" % int(round(ratio * 100.0))


func _circle_center() -> Vector2:
	var icon_px: float = float(COMPACT_ICON_PX if _compact else NORMAL_ICON_PX)
	var cx: float = CONTENT_MARGIN_LEFT + icon_px * 0.5
	var cy: float = (size.y * 0.5) if _compact else (size.y * 0.5 - 5.0)
	return Vector2(cx, cy)


func _draw() -> void:
	var pulse: float = (0.5 + 0.5 * sin(_pulse_t * 5.0)) if (ready_state and not disabled) else 0.0
	var c: Vector2 = _circle_center()
	var pr: float = COMPACT_PORTRAIT_R if _compact else NORMAL_PORTRAIT_R
	var rr: float = COMPACT_RING_R if _compact else NORMAL_RING_R

	if ready_state and not disabled:
		var g1 := Color(accent_col.r, accent_col.g, accent_col.b, 0.24 + pulse * 0.28)
		var g2 := Color(1.0, 0.9, 0.45, 0.45 + pulse * 0.4)
		draw_arc(c, rr + 3.5 + pulse * 2.5, 0.0, TAU, RING_SEGS, g1, 4.5, true)
		draw_arc(c, rr + 1.5, 0.0, TAU, RING_SEGS, g2, 2.0, true)

	draw_circle(c, pr + 1.0, UiTokens.OUTLINE)
	if portrait_tex != null:
		var pts := PackedVector2Array()
		var uvs := PackedVector2Array()
		pts.resize(RING_SEGS)
		uvs.resize(RING_SEGS)
		for i in RING_SEGS:
			var a: float = TAU * float(i) / float(RING_SEGS)
			var ca: float = cos(a)
			var sa: float = sin(a)
			pts[i] = c + Vector2(ca, sa) * pr
			uvs[i] = Vector2(0.5 + ca * 0.33, 0.34 + sa * 0.33)
		var tint: Color = Color.WHITE if ready_state else Color(0.62, 0.58, 0.72, 1.0)
		draw_polygon(pts, PackedColorArray([tint]), uvs, portrait_tex)
	else:
		draw_circle(c, pr, accent_col.darkened(0.45))

	draw_arc(c, pr, 0.0, TAU, RING_SEGS, UiTokens.OUTLINE, 2.0, true)
	draw_arc(c, rr, 0.0, TAU, RING_SEGS, Color(0.08, 0.05, 0.16, 0.85), 4.5 if _compact else 5.5, true)
	if ratio > 0.005:
		var end_a: float = -PI * 0.5 + TAU * ratio
		var segs: int = maxi(8, int(float(RING_SEGS) * ratio))
		var col: Color = accent_col.lerp(UiTokens.GOLD, 0.35) if ready_state else accent_col
		var w_arc: float = 4.0 if _compact else 5.0
		draw_arc(c, rr, -PI * 0.5, end_a, segs, col, w_arc, true)
		draw_arc(c, rr, -PI * 0.5, end_a, segs, col.lightened(0.45), 1.8, true)
		draw_circle(c + Vector2(cos(end_a), sin(end_a)) * rr, 2.5 if _compact else 3.2, Color.WHITE)

	if ready_state and not disabled and not _compact:
		for k in 4:
			var sa: float = _pulse_t * 1.4 + float(k) * PI * 0.5
			var sp: Vector2 = c + Vector2(cos(sa), sin(sa)) * (rr + 2.5)
			draw_circle(sp, 2.2 + pulse * 1.0, Color(1.0, 0.95, 0.75, 0.88))


func _make_spacer(px: int) -> ImageTexture:
	var img: Image = Image.create(px, px, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 0.0))
	return ImageTexture.create_from_image(img)
