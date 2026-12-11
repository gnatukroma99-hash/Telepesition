class_name AscendEntryBtn
extends Button
## «Вознести» entry button on HeroPanel (next to stars): kit red dot when
## GameData.ascend_auto_pick is non-empty, highlighted at level cap, hidden at top star.

var _has_dot: bool = false


func _ready() -> void:
	text = "Вознести"
	var star_tex: Texture2D = UiKit.tex("star_full")
	icon = star_tex if star_tex != null else UiIcons.get_icon("star")
	theme_type_variation = &"ChipButton"
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mouse_filter = Control.MOUSE_FILTER_PASS


func set_ascend_state(can_gain: bool, has_auto: bool, highlighted: bool) -> void:
	visible = can_gain
	_has_dot = can_gain and has_auto
	theme_type_variation = &"PrimaryButton" if highlighted else &"ChipButton"
	tooltip_text = (
		"Вознести питомца — есть подходящие питомцы"
		if has_auto
		else "Открыть окно вознесения"
	)
	queue_redraw()


func has_red_dot() -> bool:
	return _has_dot


func _draw() -> void:
	if not _has_dot:
		return
	var dot_tex: Texture2D = UiKit.tex("dot_red")
	if dot_tex != null:
		draw_texture_rect(dot_tex, Rect2(size.x - 19.0, -3.0, 22.0, 22.0), false)
		return
	var pos := Vector2(size.x - 9.0, 9.0)
	draw_circle(pos, 7.0, Color("#231338"))
	draw_circle(pos, 5.2, Color("#ff4757"))
