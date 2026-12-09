class_name SeasonBanner
extends PanelContainer
## Seasonal event banner for the normal summon tab in October (Halloween) and December (Winter):
## shows Season.title, Season.hint, «Ещё N дн.» (Season.days_left()), pumpkin-orange / icy-blue
## custom-drawn styling and small drawn autumn leaves or snowflakes. Hidden outside Oct/Dec.
## Compact mode stays single-line and slim (<= 48 px) with full hint in tooltip_text.

const HALLOWEEN_BG_NIGHT: Color = Color("#3a190d")
const HALLOWEEN_BG_DAY: Color = Color("#fff0db")
const HALLOWEEN_RIM: Color = Color("#fb923c")
const WINTER_BG_NIGHT: Color = Color("#0f2847")
const WINTER_BG_DAY: Color = Color("#e6f6ff")
const WINTER_RIM: Color = Color("#38bdf8")

var season: String = ""
var title_label: Label
var days_label: Label
var hint_label: Label
var _icon: TextureRect
var _words: BoxContainer
var _head_row: HBoxContainer
var _sep: Label
var _compact: bool = false
var _allowed: bool = true

var _sb_bg: StyleBoxFlat = StyleBoxFlat.new()
var _leaf_pts: PackedVector2Array = PackedVector2Array()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_PASS
	_sb_bg.set_border_width_all(2)
	_sb_bg.set_corner_radius_all(12)
	_leaf_pts.resize(4)

	var row: HBoxContainer = HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 8)
	add_child(row)

	_icon = TextureRect.new()
	_icon.custom_minimum_size = Vector2(28.0, 28.0)
	_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(_icon)

	_words = BoxContainer.new()
	_words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(_words)

	_head_row = HBoxContainer.new()
	_head_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_head_row.add_theme_constant_override("separation", 6)
	_words.add_child(_head_row)

	title_label = Label.new()
	title_label.theme_type_variation = &"ChipLabel"
	title_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_head_row.add_child(title_label)

	days_label = Label.new()
	days_label.name = "DaysLeftLabel"
	days_label.theme_type_variation = &"GoldLabel"
	days_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	days_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_head_row.add_child(days_label)

	_sep = Label.new()
	_sep.theme_type_variation = &"DimLabel"
	_sep.text = "·"
	_sep.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_sep.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_words.add_child(_sep)

	hint_label = Label.new()
	hint_label.theme_type_variation = &"DimLabel"
	hint_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hint_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_words.add_child(hint_label)

	if not GameData.night_mode_changed.is_connected(_on_theme_changed):
		GameData.night_mode_changed.connect(_on_theme_changed)
	_apply_layout()
	refresh()


func _exit_tree() -> void:
	if GameData.night_mode_changed.is_connected(_on_theme_changed):
		GameData.night_mode_changed.disconnect(_on_theme_changed)


func set_compact(on: bool) -> void:
	_compact = on
	if is_node_ready():
		_apply_layout()


func set_allowed(on: bool) -> void:
	_allowed = on
	refresh()


func refresh() -> void:
	season = Season.current()
	visible = _allowed and not season.is_empty()
	if not is_node_ready():
		return
	title_label.text = Season.title(season)
	hint_label.text = Season.hint(season)
	days_label.text = ("Ещё %d дн." % Season.days_left()) if visible else ""
	tooltip_text = (
		"%s · %s\n%s" % [title_label.text, days_label.text, hint_label.text]
		if visible else ""
	)
	_icon.texture = UiIcons.get_icon("pumpkin" if season == Season.HALLOWEEN else "el_ice")
	_apply_layout()
	queue_redraw()


func _on_theme_changed(_is_night: bool) -> void:
	queue_redraw()


func _apply_layout() -> void:
	theme_type_variation = &"ChipPanel" if _compact else &"InnerPanel"
	_icon.custom_minimum_size = Vector2.ONE * (20.0 if _compact else 26.0)
	_words.vertical = not _compact
	_words.add_theme_constant_override("separation", 4 if _compact else 2)
	title_label.size_flags_horizontal = (
		Control.SIZE_SHRINK_BEGIN if _compact else Control.SIZE_EXPAND_FILL
	)
	title_label.text_overrun_behavior = (
		TextServer.OVERRUN_NO_TRIMMING if _compact else TextServer.OVERRUN_TRIM_ELLIPSIS
	)
	_sep.visible = _compact
	hint_label.visible = true
	hint_label.autowrap_mode = (
		TextServer.AUTOWRAP_OFF if _compact else TextServer.AUTOWRAP_WORD_SMART
	)
	hint_label.text_overrun_behavior = (
		TextServer.OVERRUN_TRIM_ELLIPSIS if _compact else TextServer.OVERRUN_NO_TRIMMING
	)


func _draw() -> void:
	if not visible or season.is_empty():
		return
	var r := Rect2(Vector2.ZERO, size)
	if r.size.x <= 12.0 or r.size.y <= 12.0:
		return
	var is_oct: bool = season == Season.HALLOWEEN
	var is_night: bool = GameData.night_mode
	_sb_bg.bg_color = (
		(HALLOWEEN_BG_NIGHT if is_night else HALLOWEEN_BG_DAY) if is_oct
		else (WINTER_BG_NIGHT if is_night else WINTER_BG_DAY)
	)
	_sb_bg.border_color = HALLOWEEN_RIM if is_oct else WINTER_RIM
	draw_style_box(_sb_bg, r)

	# Small seasonal decor drawn in the corners: autumn leaves (Oct) or snowflakes (Dec)
	var dec_a: float = 0.42 if _compact else 0.68
	if is_oct:
		_draw_leaf(Vector2(r.size.x - 10.0, 9.0), 4.8, Color("#fb923c", dec_a), -0.45)
		_draw_leaf(Vector2(r.size.x - 18.0, r.size.y - 8.0), 4.0, Color("#f59e0b", dec_a * 0.8), 0.5)
		_draw_leaf(Vector2(10.0, r.size.y - 8.0), 3.8, Color("#ea580c", dec_a * 0.65), -0.8)
	else:
		_draw_snowflake(Vector2(r.size.x - 10.0, 9.0), 4.8, Color("#7dd3fc", dec_a))
		_draw_snowflake(Vector2(r.size.x - 18.0, r.size.y - 8.0), 3.8, Color("#bae6fd", dec_a * 0.8))
		draw_circle(Vector2(10.0, r.size.y - 8.0), 2.0, Color("#e0f2fe", dec_a * 0.75))


func _draw_leaf(c: Vector2, sz: float, col: Color, rot: float) -> void:
	var ux := Vector2(cos(rot), sin(rot))
	var uy := Vector2(-ux.y, ux.x)
	_leaf_pts[0] = c - ux * sz
	_leaf_pts[1] = c + uy * (sz * 0.55)
	_leaf_pts[2] = c + ux * sz
	_leaf_pts[3] = c - uy * (sz * 0.55)
	draw_colored_polygon(_leaf_pts, col)
	draw_line(c - ux * (sz * 1.25), c + ux * (sz * 0.4), col.darkened(0.25), 1.2, true)


func _draw_snowflake(c: Vector2, rad: float, col: Color) -> void:
	for k in range(3):
		var a: float = float(k) * PI / 3.0
		var v := Vector2(cos(a), sin(a)) * rad
		draw_line(c - v, c + v, col, 1.4, true)
	draw_circle(c, rad * 0.25, col)
