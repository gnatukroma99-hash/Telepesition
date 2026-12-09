class_name SummonActionButton
extends Button
## Ornate gold gacha summon button with custom-drawn beveled frame + side gems,
## bold title («Призыв ×1» / «Призыв ×10»), and a high-contrast inset CurrencyRow price pill.

const FONT_EXTRABOLD: Font = preload("res://assets/fonts/Nunito-ExtraBold.ttf")
const TITLE_OUTLINE: Color = Color("#3b1c08")
const GOLD_MID: Color = Color("#f5a623")
const GOLD_BOT: Color = Color("#c96f0c")
const GOLD_RIM: Color = Color("#fff3b8")
const STAR_MID: Color = Color("#9333ea")
const STAR_BOT: Color = Color("#6b21a8")
const STAR_RIM: Color = Color("#ffe082")
const DIS_FILL: Color = Color("#4a3f5c")
const DIS_RIM: Color = Color("#7b6f94")

var _title_lbl: Label
var _price_row: CurrencyRow
var _vbox: VBoxContainer
var _margin: MarginContainer
var _accent_star: bool = false
var _compact: bool = false
var _title_text: String = ""
var _cost: Dictionary = {}
var _title_settings: LabelSettings

var _sb_shadow: StyleBoxFlat = StyleBoxFlat.new()
var _sb_body: StyleBoxFlat = StyleBoxFlat.new()
var _sb_inner: StyleBoxFlat = StyleBoxFlat.new()
var _sb_gloss: StyleBoxFlat = StyleBoxFlat.new()
var _sb_pill: StyleBoxFlat = StyleBoxFlat.new()
var _sb_focus: StyleBoxFlat = StyleBoxFlat.new()
var _gem_pts: PackedVector2Array = PackedVector2Array()
var _gem_line: PackedVector2Array = PackedVector2Array()


func _ready() -> void:
	text = ""
	theme_type_variation = &"PrimaryButton"
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_init_styles()
	_build_children()
	_apply_compact()
	mouse_entered.connect(queue_redraw)
	mouse_exited.connect(queue_redraw)
	button_down.connect(queue_redraw)
	button_up.connect(queue_redraw)
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)


func setup(title: String, cost: Dictionary, is_star: bool) -> void:
	_title_text = title
	_cost = cost.duplicate()
	_accent_star = is_star
	if is_node_ready():
		_title_lbl.text = _title_text
		_price_row.set_price(_cost)
		queue_redraw()


func set_price(cost: Dictionary) -> void:
	_cost = cost.duplicate()
	if is_instance_valid(_price_row):
		_price_row.set_price(_cost)
	queue_redraw()


func set_compact(on: bool) -> void:
	_compact = on
	if is_node_ready():
		_apply_compact()


func get_title_text() -> String:
	return _title_lbl.text if is_instance_valid(_title_lbl) else _title_text


func _notification(what: int) -> void:
	if what == NOTIFICATION_THEME_CHANGED or what == NOTIFICATION_RESIZED:
		queue_redraw()


func _init_styles() -> void:
	_sb_shadow.bg_color = Color(0.08, 0.03, 0.16, 0.60)
	_sb_shadow.set_corner_radius_all(16)
	_sb_body.border_color = UiTokens.OUTLINE
	_sb_body.set_border_width_all(3)
	_sb_body.set_corner_radius_all(16)
	_sb_inner.bg_color = Color(0.0, 0.0, 0.0, 0.0)
	_sb_inner.set_border_width_all(2)
	_sb_inner.set_corner_radius_all(12)
	_sb_gloss.set_corner_radius_all(10)
	_sb_pill.bg_color = Color(0.11, 0.06, 0.22, 0.78)
	_sb_pill.set_corner_radius_all(10)
	_sb_focus.bg_color = Color(0.0, 0.0, 0.0, 0.0)
	_sb_focus.border_color = Color("#67e8f9")
	_sb_focus.set_border_width_all(3)
	_sb_focus.set_corner_radius_all(18)
	_gem_pts.resize(4)
	_gem_line.resize(5)


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	if r.size.x <= 8.0 or r.size.y <= 8.0:
		return
	var hovered: bool = is_hovered() and not disabled
	var pressed_now: bool = button_pressed and not disabled
	var y_off: float = 2.0 if pressed_now else 0.0
	var body := Rect2(r.position + Vector2(2.0, 2.0 + y_off), r.size - Vector2(4.0, 6.0))
	draw_style_box(_sb_shadow, Rect2(body.position + Vector2(0.0, 4.0), body.size))

	var fill_col: Color = DIS_FILL
	var rim_col: Color = DIS_RIM
	var top_shine: Color = Color(1.0, 1.0, 1.0, 0.10)
	if not disabled:
		fill_col = STAR_MID if _accent_star else GOLD_MID
		rim_col = STAR_RIM if _accent_star else GOLD_RIM
		if hovered:
			fill_col = fill_col.lightened(0.12)
		if pressed_now:
			fill_col = (STAR_BOT if _accent_star else GOLD_BOT).lightened(0.08)
		top_shine = Color(1.0, 0.98, 0.88, 0.30 if hovered else 0.20)

	_sb_body.bg_color = fill_col
	draw_style_box(_sb_body, body)
	var inner := body.grow(-3.5)
	_sb_inner.border_color = rim_col
	draw_style_box(_sb_inner, inner)

	var gloss := Rect2(
		inner.position + Vector2(4.0, 2.0),
		Vector2(inner.size.x - 8.0, inner.size.y * 0.42)
	)
	_sb_gloss.bg_color = top_shine
	draw_style_box(_sb_gloss, gloss)

	if is_instance_valid(_price_row) and _price_row.size.x > 4.0 and _price_row.size.y > 4.0:
		var pr_pos: Vector2 = _price_row.get_global_rect().position - get_global_rect().position
		var pr := Rect2(pr_pos + Vector2(0.0, y_off), _price_row.size).grow_individual(
			10.0, 2.0, 10.0, 2.0
		)
		pr = pr.intersection(inner.grow(-2.0))
		if pr.size.x > 4.0 and pr.size.y > 4.0:
			draw_style_box(_sb_pill, pr)

	var gem_col: Color = Color("#94a3b8")
	if not disabled:
		gem_col = Color("#67e8f9") if _accent_star else Color("#fff4c2")
	var cy: float = body.position.y + body.size.y * 0.5
	_draw_gem(Vector2(body.position.x + 14.0, cy), 6.0, gem_col)
	_draw_gem(Vector2(body.end.x - 14.0, cy), 6.0, gem_col)

	if has_focus():
		draw_style_box(_sb_focus, r.grow(-1.0))


func _draw_gem(c: Vector2, rad: float, col: Color) -> void:
	_gem_pts[0] = c + Vector2(0.0, -rad)
	_gem_pts[1] = c + Vector2(rad, 0.0)
	_gem_pts[2] = c + Vector2(0.0, rad)
	_gem_pts[3] = c + Vector2(-rad, 0.0)
	for i in 4:
		_gem_line[i] = _gem_pts[i]
	_gem_line[4] = _gem_pts[0]
	draw_colored_polygon(_gem_pts, col)
	draw_polyline(_gem_line, UiTokens.OUTLINE, 1.5, true)


func _build_children() -> void:
	_margin = MarginContainer.new()
	_margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_margin)

	_vbox = VBoxContainer.new()
	_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	_vbox.add_theme_constant_override("separation", 3)
	_margin.add_child(_vbox)

	_title_settings = LabelSettings.new()
	_title_settings.font = FONT_EXTRABOLD
	_title_settings.font_size = 20
	_title_settings.font_color = Color("#fffdf5")
	_title_settings.outline_size = 5
	_title_settings.outline_color = TITLE_OUTLINE

	_title_lbl = Label.new()
	_title_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_title_lbl.label_settings = _title_settings
	_vbox.add_child(_title_lbl)

	_price_row = CurrencyRow.new()
	_price_row.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_price_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var night_th: Theme = UiWindow.get_theme_for_mode(true)
	if night_th != null:
		_price_row.theme = night_th
	_price_row.resized.connect(queue_redraw)
	_vbox.add_child(_price_row)
	if not _title_text.is_empty():
		_title_lbl.text = _title_text
	if not _cost.is_empty():
		_price_row.set_price(_cost)


func _apply_compact() -> void:
	var pad_x: int = 24 if _compact else 30
	var pad_y: int = 5 if _compact else 8
	_margin.add_theme_constant_override("margin_left", pad_x)
	_margin.add_theme_constant_override("margin_right", pad_x)
	_margin.add_theme_constant_override("margin_top", pad_y)
	_margin.add_theme_constant_override("margin_bottom", pad_y)
	_title_settings.font_size = 18 if _compact else 21
	_price_row.set_icon_px(18.0 if _compact else 20.0)
	var min_h: float = 68.0 if _compact else 78.0
	var min_w: float = 202.0 if _compact else 234.0
	custom_minimum_size = Vector2(min_w, min_h)
