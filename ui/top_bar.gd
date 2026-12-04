class_name TopBar
extends PanelContainer
## Top shell bar: logo title, custard currency chip (0.5 s count-up + icon pulse),
## time-of-day selector and settings button.

signal time_cycle_pressed
signal settings_pressed

const CUSTARD_COUNT_SEC: float = 0.5
const AUTO_ICON_SVG: String = """
<svg xmlns="http://www.w3.org/2000/svg" width="64" height="64" viewBox="0 0 64 64">
  <circle cx="32" cy="32" r="23" fill="#d0baff" stroke="#231338" stroke-width="4"/>
  <circle cx="32" cy="32" r="17" fill="#fff2d6"/>
  <path d="M32 20v12l8 5" fill="none" stroke="#523b83" stroke-width="4" stroke-linecap="round"/>
</svg>
"""

var _compact: bool = false
var _displayed_custard: int = 0
var _target_custard: int = 0
var _count_tw: Tween = null
var _icon_tw: Tween = null
var _auto_icon: Texture2D

@onready var title_lbl: Label = $Row/TitleLabel
@onready var custard_chip: PanelContainer = $Row/CustardChip
@onready var custard_icon: TextureRect = $Row/CustardChip/ChipRow/CustardIcon
@onready var custard_lbl: Label = $Row/CustardChip/ChipRow/CustardValue
@onready var night_btn: Button = $Row/NightButton
@onready var settings_btn: Button = $Row/SettingsButton
@onready var _row: HBoxContainer = $Row


func _ready() -> void:
	custard_icon.texture = UiIcons.get_icon("custard")
	settings_btn.icon = UiIcons.get_icon("settings")
	var clock := Image.new()
	if clock.load_svg_from_string(AUTO_ICON_SVG.strip_edges()) == OK:
		_auto_icon = ImageTexture.create_from_image(clock)
	night_btn.pressed.connect(func() -> void: time_cycle_pressed.emit())
	settings_btn.pressed.connect(func() -> void: settings_pressed.emit())
	_displayed_custard = GameData.custard
	_target_custard = GameData.custard
	set_custard(GameData.custard, false)
	set_time_mode(Settings.time_mode)
	_apply_compact()
	UiFx.register_top_bar(self)


func _exit_tree() -> void:
	_kill_custard_tweens()
	UiFx.unregister_top_bar(self)


func set_custard(value: int, animate: bool = true) -> void:
	if not is_instance_valid(custard_lbl):
		return
	_target_custard = value
	_kill_count_tween()
	if not animate or not is_inside_tree() or _displayed_custard == value:
		_displayed_custard = value
		custard_lbl.text = str(value)
		return
	var start_val: int = _displayed_custard
	_count_tw = create_tween()
	_count_tw.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_count_tw.tween_method(_set_displayed_custard, start_val, value, CUSTARD_COUNT_SEC)
	pulse_custard_icon()


func hold_custard_at(shown_value: int) -> void:
	if not is_instance_valid(custard_lbl):
		return
	_kill_count_tween()
	_displayed_custard = shown_value
	custard_lbl.text = str(shown_value)


func get_displayed_custard() -> int:
	return _displayed_custard


func get_custard_target_global_pos() -> Vector2:
	if is_instance_valid(custard_icon) and custard_icon.size.x > 0.0:
		return custard_icon.get_global_rect().get_center()
	if is_instance_valid(custard_chip) and custard_chip.size.x > 0.0:
		return custard_chip.get_global_rect().get_center()
	return global_position + Vector2(size.x * 0.75, size.y * 0.5)


func pulse_custard_icon() -> void:
	if not is_inside_tree():
		return
	if is_instance_valid(custard_icon) and custard_icon.is_visible_in_tree():
		custard_icon.pivot_offset = custard_icon.size * 0.5
		if _icon_tw != null and _icon_tw.is_valid():
			_icon_tw.kill()
		_icon_tw = create_tween()
		_icon_tw.tween_property(
			custard_icon, "scale", Vector2(1.32, 1.32), 0.11
		).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_icon_tw.tween_property(
			custard_icon, "scale", Vector2.ONE, 0.16
		).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	if is_instance_valid(custard_chip) and custard_chip.is_visible_in_tree():
		custard_chip.pivot_offset = custard_chip.size * 0.5
		custard_chip.scale = Vector2.ONE
		TweenFX.pulsate(custard_chip, 0.24, 1.12)


func set_time_mode(mode: String) -> void:
	if not is_instance_valid(night_btn):
		return
	match mode:
		"day":
			night_btn.icon = UiIcons.get_icon("day")
			night_btn.tooltip_text = "Время суток: День"
		"night":
			night_btn.icon = UiIcons.get_icon("night")
			night_btn.tooltip_text = "Время суток: Ночь"
		_:
			night_btn.icon = _auto_icon
			night_btn.tooltip_text = "Время суток: Авто"


func set_compact(on: bool) -> void:
	if _compact == on:
		return
	_compact = on
	_apply_compact()


func _set_displayed_custard(val: int) -> void:
	_displayed_custard = val
	if is_instance_valid(custard_lbl):
		custard_lbl.text = str(val)


func _kill_count_tween() -> void:
	if _count_tw != null and _count_tw.is_valid():
		_count_tw.kill()
	_count_tw = null


func _kill_custard_tweens() -> void:
	_kill_count_tween()
	if _icon_tw != null and _icon_tw.is_valid():
		_icon_tw.kill()
	_icon_tw = null


func _apply_compact() -> void:
	if not is_instance_valid(night_btn):
		return
	var sz: float = float(UiTokens.TOUCH_MIN_COMPACT if _compact else UiTokens.TOUCH_MIN)
	var btn_min := Vector2(sz, sz)
	night_btn.custom_minimum_size = btn_min
	settings_btn.custom_minimum_size = btn_min
	title_lbl.theme_type_variation = &"SubtitleLabel" if _compact else &"TitleLabel"
	_row.add_theme_constant_override("separation", UiTokens.SP_1 if _compact else 12)
