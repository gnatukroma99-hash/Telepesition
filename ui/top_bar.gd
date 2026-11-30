class_name TopBar
extends PanelContainer
## Top shell bar: logo title, custard currency chip (pulses on change), day/night & settings.

signal night_toggle_pressed
signal settings_pressed

@onready var title_lbl: Label = $Row/TitleLabel
@onready var custard_chip: PanelContainer = $Row/CustardChip
@onready var custard_icon: TextureRect = $Row/CustardChip/ChipRow/CustardIcon
@onready var custard_lbl: Label = $Row/CustardChip/ChipRow/CustardValue
@onready var night_btn: Button = $Row/NightButton
@onready var settings_btn: Button = $Row/SettingsButton
@onready var _row: HBoxContainer = $Row

var _compact: bool = false


func _ready() -> void:
	custard_icon.texture = UiIcons.get_icon("custard")
	settings_btn.icon = UiIcons.get_icon("settings")
	night_btn.pressed.connect(func() -> void: night_toggle_pressed.emit())
	settings_btn.pressed.connect(func() -> void: settings_pressed.emit())
	set_custard(GameData.custard, false)
	set_night_mode(GameData.night_mode)
	_apply_compact()


func set_custard(value: int, pulse: bool = true) -> void:
	if not is_instance_valid(custard_lbl):
		return
	custard_lbl.text = str(value)
	if pulse and is_instance_valid(custard_chip) and custard_chip.is_visible_in_tree():
		custard_chip.pivot_offset = custard_chip.size * 0.5
		custard_chip.scale = Vector2.ONE
		TweenFX.pulsate(custard_chip, 0.24, 1.14)


func set_night_mode(is_night: bool) -> void:
	if not is_instance_valid(night_btn):
		return
	night_btn.icon = UiIcons.get_icon("night" if is_night else "day")
	night_btn.tooltip_text = "Ночь" if is_night else "День"


func set_compact(on: bool) -> void:
	if _compact == on:
		return
	_compact = on
	_apply_compact()


func _apply_compact() -> void:
	if not is_instance_valid(night_btn):
		return
	var sz: float = float(UiTokens.TOUCH_MIN_COMPACT if _compact else UiTokens.TOUCH_MIN)
	var btn_min := Vector2(sz, sz)
	night_btn.custom_minimum_size = btn_min
	settings_btn.custom_minimum_size = btn_min
	title_lbl.theme_type_variation = &"SubtitleLabel" if _compact else &"TitleLabel"
	_row.add_theme_constant_override("separation", UiTokens.SP_1 if _compact else 12)
