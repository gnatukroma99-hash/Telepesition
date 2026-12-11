class_name QuestBoardFrame
extends MarginContainer
## R15 painted wooden notice-board frame drawn from kit pieces + warm wood tones (no new art).

const FONT_BOLD: Font = preload("res://assets/fonts/Nunito-ExtraBold.ttf")

var _night: bool = true
var _compact: bool = false


static func style_board_label(lbl: Label, gold: bool = false) -> void:
	var ls := LabelSettings.new()
	ls.font = FONT_BOLD
	ls.font_size = 17 if gold else 16
	ls.font_color = Color("#ffe58a") if gold else Color("#fff4db")
	ls.outline_size = 4
	ls.outline_color = Color("#2a1407")
	lbl.label_settings = ls


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_PASS
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_night = GameData.night_mode
	if not GameData.night_mode_changed.is_connected(_on_night_changed):
		GameData.night_mode_changed.connect(_on_night_changed)
	_apply_pad()


func _exit_tree() -> void:
	if GameData.night_mode_changed.is_connected(_on_night_changed):
		GameData.night_mode_changed.disconnect(_on_night_changed)


func set_compact(on: bool) -> void:
	_compact = on
	_apply_pad()
	queue_redraw()


func _apply_pad() -> void:
	var h: int = 10 if _compact else 18
	var v: int = 8 if _compact else 16
	add_theme_constant_override("margin_left", h)
	add_theme_constant_override("margin_right", h)
	add_theme_constant_override("margin_top", v)
	add_theme_constant_override("margin_bottom", v)


func _on_night_changed(is_night: bool) -> void:
	_night = is_night
	queue_redraw()


func _draw() -> void:
	var w: float = size.x
	var h: float = size.y
	if w < 16.0 or h < 16.0:
		return
	var outer_col := Color("#3a2010") if _night else Color("#5e3418")
	var frame_col := Color("#55311b") if _night else Color("#8a522a")
	var plank_a := Color("#452718") if _night else Color("#784826")
	var plank_b := Color("#3c2114") if _night else Color("#6c3f20")
	var seam_col := Color("#261209", 0.55) if _night else Color("#47250e", 0.45)
	var gold_trim := Color("#d9a84a", 0.72)

	draw_rect(Rect2(0.0, 0.0, w, h), outer_col)
	draw_rect(Rect2(3.0, 3.0, w - 6.0, h - 6.0), frame_col)
	var inner := Rect2(8.0, 8.0, w - 16.0, h - 16.0)
	draw_rect(inner, plank_a)

	var planks: int = 6
	var step: float = inner.size.y / float(planks)
	for i: int in range(planks):
		var py: float = inner.position.y + float(i) * step
		if i % 2 == 1:
			draw_rect(Rect2(inner.position.x, py, inner.size.x, step), plank_b)
		if i > 0:
			draw_line(
				Vector2(inner.position.x, py), Vector2(inner.end.x, py), seam_col, 1.5
			)

	draw_circle(
		Vector2(inner.position.x + 28.0, inner.position.y + 24.0),
		minf(w, h) * 0.28, Color(1.0, 0.84, 0.44, 0.09 if _night else 0.12)
	)
	draw_rect(inner, gold_trim, false, 2.0)

	var c_sz: float = 22.0 if _compact else 30.0
	var c_bl: Texture2D = UiKit.tex("corner_bl")
	var c_br: Texture2D = UiKit.tex("corner_br")
	if c_bl != null:
		draw_texture_rect(c_bl, Rect2(4.0, h - c_sz - 4.0, c_sz, c_sz), false)
	if c_br != null:
		draw_texture_rect(c_br, Rect2(w - c_sz - 4.0, h - c_sz - 4.0, c_sz, c_sz), false)
	for rx: float in [9.0, w - 9.0]:
		draw_circle(Vector2(rx, 9.0), 3.6, Color("#2c1608"))
		draw_circle(Vector2(rx, 9.0), 2.4, Color("#f2c96b"))
