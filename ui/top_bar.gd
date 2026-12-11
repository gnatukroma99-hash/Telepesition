class_name TopBar
extends PanelContainer
## Top AFK shell bar (R01 top): team leader medallion + team power plate on the left,
## currency pills (kit icons + tap tooltip + count-up) and day/night + settings medallions right.

signal time_cycle_pressed
signal settings_pressed
signal leader_pressed

const COUNT_SEC: float = 0.5
const PORTRAIT_BAKE_PX: int = 128
const CURRENCY_TIPS: Dictionary = {
	"custard": "Пузи-крем — нужен для повышения уровня питомцев",
	"exp": "Опыт — нужен для повышения уровня питомцев",
	"scroll": "Свитки призыва — открывают новых питомцев в Портале",
	"star_scroll": "Звёздные свитки — для звёздного призыва редких питомцев",
	"crystal": "Кристаллы — для призыва и быстрого похода",
}
const AUTO_ICON_SVG: String = """
<svg xmlns="http://www.w3.org/2000/svg" width="64" height="64" viewBox="0 0 64 64">
  <circle cx="32" cy="32" r="23" fill="#d0baff" stroke="#231338" stroke-width="4"/>
  <circle cx="32" cy="32" r="17" fill="#fff2d6"/>
  <path d="M32 20v12l8 5" fill="none" stroke="#523b83" stroke-width="4" stroke-linecap="round"/>
</svg>
"""

var _compact: bool = false
var _displayed: Dictionary = {}
var _target: Dictionary = {}
var _count_tw: Dictionary = {}
var _icon_tw: Dictionary = {}
var _chips: Dictionary = {}
var _icons: Dictionary = {}
var _labels: Dictionary = {}
var _auto_icon: Texture2D
var _leader_portrait_key: String = ""

@onready var leader_btn: Button = $Row/LeaderButton
@onready var title_lbl: Label = $Row/LeaderButton/LeaderRow/PowerPlate/Pad/PowerCol/TitleLabel
@onready var power_lbl: Label = $Row/LeaderButton/LeaderRow/PowerPlate/Pad/PowerCol/PowerValue
@onready var custard_chip: PanelContainer = $Row/CurrenciesRow/CustardChip
@onready var custard_icon: TextureRect = $Row/CurrenciesRow/CustardChip/ChipRow/CustardIcon
@onready var custard_lbl: Label = $Row/CurrenciesRow/CustardChip/ChipRow/CustardValue
@onready var night_btn: Button = $Row/NightButton
@onready var settings_btn: Button = $Row/SettingsButton
@onready var _row: HBoxContainer = $Row
@onready var _currencies_row: HBoxContainer = $Row/CurrenciesRow
@onready var _leader_row: HBoxContainer = $Row/LeaderButton/LeaderRow
@onready var _leader_medal: Control = $Row/LeaderButton/LeaderRow/LeaderMedal
@onready var _leader_frame: TextureRect = $Row/LeaderButton/LeaderRow/LeaderMedal/Frame
@onready var _leader_clip: Panel = $Row/LeaderButton/LeaderRow/LeaderMedal/PortraitClip
@onready var _leader_portrait: TextureRect = (
	$Row/LeaderButton/LeaderRow/LeaderMedal/PortraitClip/Portrait
)


func _ready() -> void:
	_setup_currency_chips()
	settings_btn.icon = UiIcons.get_icon("settings")
	var clock := Image.new()
	if clock.load_svg_from_string(AUTO_ICON_SVG.strip_edges()) == OK:
		_auto_icon = ImageTexture.create_from_image(clock)
	leader_btn.pressed.connect(_on_leader_pressed)
	_leader_row.minimum_size_changed.connect(_sync_leader_btn_size)
	night_btn.pressed.connect(func() -> void: time_cycle_pressed.emit())
	settings_btn.pressed.connect(func() -> void: settings_pressed.emit())
	_connect_signals()
	refresh_all(false)
	refresh_leader()
	set_time_mode(Settings.time_mode)
	_apply_compact()
	UiFx.register_top_bar(self)


func _exit_tree() -> void:
	_kill_all_tweens()
	_disconnect_signals()
	UiFx.unregister_top_bar(self)


func refresh_all(animate: bool = false) -> void:
	for id: String in AfkRules.CURRENCIES:
		set_currency(id, GameData.currency(id), animate)
	refresh_leader()


func refresh_leader() -> void:
	if is_instance_valid(power_lbl):
		power_lbl.text = CurrencyRow.format_amount(GameData.team_power(), _use_short_numbers())
	if not is_instance_valid(_leader_frame) or not is_instance_valid(_leader_clip):
		return
	var team: Array = GameData.team_units()
	var leader: Dictionary = {}
	if not team.is_empty():
		leader = team[0] as Dictionary
	elif not GameData.roster.is_empty():
		leader = GameData.roster[0] as Dictionary
	if leader.is_empty():
		_leader_portrait_key = ""
		_leader_frame.texture = UiKit.tex("medal_helmet")
		_leader_clip.visible = false
		return
	_leader_portrait_key = Portraits.key_for(leader, PORTRAIT_BAKE_PX)
	var tex: Texture2D = Portraits.get_portrait(leader, PORTRAIT_BAKE_PX)
	if tex != null:
		_leader_frame.texture = UiKit.tex("medal_empty")
		_leader_portrait.texture = tex
		_leader_clip.visible = true
	else:
		_leader_frame.texture = UiKit.tex("medal_helmet")
		_leader_clip.visible = false


func set_currency(id: String, value: int, animate: bool = true) -> void:
	if not _labels.has(id):
		return
	var lbl: Label = _labels[id] as Label
	if not is_instance_valid(lbl):
		return
	var prev_displayed: int = int(_displayed.get(id, 0))
	var prev_target: int = int(_target.get(id, -1))
	var existing_tw: Tween = _count_tw.get(id, null) as Tween
	if animate and prev_target == value and existing_tw != null and existing_tw.is_valid():
		return
	_target[id] = value
	_kill_count_tween(id)
	if not animate or not is_inside_tree() or prev_displayed == value:
		_set_displayed(value, id)
		return
	_update_chip_visibility(id, maxi(prev_displayed, value))
	var tw: Tween = create_tween()
	tw.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_method(_set_displayed.bind(id), prev_displayed, value, COUNT_SEC)
	_count_tw[id] = tw
	pulse_currency_icon(id)


func get_displayed_currency(id: String) -> int:
	return int(_displayed.get(id, 0))


func get_currency_target_global_pos(id: String) -> Vector2:
	var icon: TextureRect = _icons.get(id, null) as TextureRect
	if is_instance_valid(icon) and icon.is_visible_in_tree() and icon.size.x > 0.0:
		return icon.get_global_rect().get_center()
	var chip: PanelContainer = _chips.get(id, null) as PanelContainer
	if is_instance_valid(chip) and chip.is_visible_in_tree() and chip.size.x > 0.0:
		return chip.get_global_rect().get_center()
	return global_position + Vector2(size.x * 0.75, size.y * 0.5)


func pulse_currency_icon(id: String) -> void:
	if not is_inside_tree():
		return
	var icon: TextureRect = _icons.get(id, null) as TextureRect
	if is_instance_valid(icon) and icon.is_visible_in_tree():
		icon.pivot_offset = icon.size * 0.5
		var old_tw: Tween = _icon_tw.get(id, null) as Tween
		if old_tw != null and old_tw.is_valid():
			old_tw.kill()
		var tw: Tween = create_tween()
		tw.tween_property(
			icon, "scale", Vector2(1.32, 1.32), 0.11
		).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(
			icon, "scale", Vector2.ONE, 0.16
		).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		_icon_tw[id] = tw
	var chip: PanelContainer = _chips.get(id, null) as PanelContainer
	if is_instance_valid(chip) and chip.is_visible_in_tree():
		chip.pivot_offset = chip.size * 0.5
		chip.scale = Vector2.ONE
		TweenFX.pulsate(chip, 0.24, 1.12)


func set_custard(value: int, animate: bool = true) -> void:
	set_currency("custard", value, animate)


func hold_custard_at(shown_value: int) -> void:
	if not is_instance_valid(custard_lbl):
		return
	_kill_count_tween("custard")
	_target["custard"] = shown_value
	_set_displayed(shown_value, "custard")


func get_displayed_custard() -> int:
	return get_displayed_currency("custard")


func get_custard_target_global_pos() -> Vector2:
	return get_currency_target_global_pos("custard")


func pulse_custard_icon() -> void:
	pulse_currency_icon("custard")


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


func _setup_currency_chips() -> void:
	custard_icon.texture = UiIcons.get_icon("custard")
	custard_chip.tooltip_text = _currency_tip("custard")
	_make_chip_tappable(custard_chip)
	_chips["custard"] = custard_chip
	_icons["custard"] = custard_icon
	_labels["custard"] = custard_lbl
	for id: String in AfkRules.CURRENCIES:
		if id == "custard":
			continue
		var chip := PanelContainer.new()
		chip.name = id.to_pascal_case() + "Chip"
		chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		chip.theme_type_variation = &"DarkPlatePanel"
		chip.tooltip_text = _currency_tip(id)
		_make_chip_tappable(chip)
		var row := HBoxContainer.new()
		row.name = "ChipRow"
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_theme_constant_override("separation", 6)
		chip.add_child(row)
		var icon := TextureRect.new()
		icon.name = "Icon"
		icon.custom_minimum_size = Vector2(26.0, 26.0)
		icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.texture = UiIcons.get_icon(str(AfkRules.ICONS[id]))
		row.add_child(icon)
		var lbl := Label.new()
		lbl.name = "Value"
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lbl.theme_type_variation = &"DarkPlateLabel"
		lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		lbl.text = "0"
		row.add_child(lbl)
		_currencies_row.add_child(chip)
		_chips[id] = chip
		_icons[id] = icon
		_labels[id] = lbl


func _currency_tip(id: String) -> String:
	return str(CURRENCY_TIPS.get(id, AfkRules.currency_name(id)))


func _make_chip_tappable(chip: PanelContainer) -> void:
	chip.mouse_filter = Control.MOUSE_FILTER_STOP
	chip.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	chip.gui_input.connect(_on_chip_input.bind(chip))


func _on_chip_input(event: InputEvent, chip: PanelContainer) -> void:
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			UiFx.show_tooltip(chip)
			chip.accept_event()
	elif event is InputEventScreenTouch:
		var st: InputEventScreenTouch = event
		if st.pressed and st.device != InputEvent.DEVICE_ID_EMULATION:
			UiFx.show_tooltip(chip)
			chip.accept_event()


func _on_leader_pressed() -> void:
	leader_pressed.emit()
	var n: Node = get_parent()
	while n != null:
		if n.has_method("request_tab"):
			n.call("request_tab", "home")
			return
		n = n.get_parent()


func _on_currency_changed(id: String, value: int) -> void:
	if id == "custard" and UiFx.is_custard_flight_active():
		return
	set_currency(id, value, true)


func _on_progress_reset() -> void:
	refresh_all(false)


func _on_unit_changed(_uid: int, _val: int) -> void:
	refresh_leader()


func _on_portrait_ready(key: String) -> void:
	if key == _leader_portrait_key and not key.is_empty():
		refresh_leader()


func _use_short_numbers() -> bool:
	return _compact or Platform.is_phone()


func _set_displayed(val: int, id: String) -> void:
	_displayed[id] = val
	var lbl: Label = _labels.get(id, null) as Label
	if is_instance_valid(lbl):
		lbl.text = CurrencyRow.format_amount(val, _use_short_numbers())
	_update_chip_visibility(id, val)


func _update_chip_visibility(id: String, val: int) -> void:
	if id != "star_scroll":
		return
	var chip: PanelContainer = _chips.get(id, null) as PanelContainer
	if is_instance_valid(chip):
		chip.visible = val > 0 or int(_target.get(id, 0)) > 0


func _kill_count_tween(id: String) -> void:
	var tw: Tween = _count_tw.get(id, null) as Tween
	if tw != null and tw.is_valid():
		tw.kill()
	_count_tw.erase(id)


func _kill_all_tweens() -> void:
	for id: String in _count_tw.keys():
		_kill_count_tween(id)
	for id: String in _icon_tw.keys():
		var tw: Tween = _icon_tw.get(id, null) as Tween
		if tw != null and tw.is_valid():
			tw.kill()
	_icon_tw.clear()


func _sync_leader_btn_size() -> void:
	if not is_instance_valid(leader_btn) or not is_instance_valid(_leader_row):
		return
	var base_w: float = 182.0 if _compact else 218.0
	var base_h: float = float(UiTokens.TOUCH_MIN_COMPACT if _compact else 54)
	var rmin: Vector2 = _leader_row.get_combined_minimum_size()
	leader_btn.custom_minimum_size = Vector2(maxf(base_w, rmin.x), maxf(base_h, rmin.y))


func _apply_compact() -> void:
	if not is_instance_valid(night_btn):
		return
	var sz: float = float(UiTokens.TOUCH_MIN_COMPACT if _compact else UiTokens.TOUCH_MIN)
	var btn_min := Vector2(sz, sz)
	night_btn.custom_minimum_size = btn_min
	settings_btn.custom_minimum_size = btn_min
	var medal_px: float = 48.0 if _compact else 54.0
	_leader_medal.custom_minimum_size = Vector2(medal_px, medal_px)
	_sync_leader_btn_size()
	_row.add_theme_constant_override("separation", 6 if _compact else 10)
	_currencies_row.add_theme_constant_override("separation", 5 if _compact else 8)
	var icon_px: float = 22.0 if _compact else 26.0
	var inner_sep: int = 4 if _compact else 6
	for id: String in AfkRules.CURRENCIES:
		var icon: TextureRect = _icons.get(id, null) as TextureRect
		if is_instance_valid(icon):
			icon.custom_minimum_size = Vector2(icon_px, icon_px)
		var chip: PanelContainer = _chips.get(id, null) as PanelContainer
		if is_instance_valid(chip) and chip.get_child_count() > 0:
			var row: HBoxContainer = chip.get_child(0) as HBoxContainer
			if row != null:
				row.add_theme_constant_override("separation", inner_sep)
		_set_displayed(int(_displayed.get(id, GameData.currency(id))), id)
	refresh_leader()


func _connect_signals() -> void:
	if not GameData.currency_changed.is_connected(_on_currency_changed):
		GameData.currency_changed.connect(_on_currency_changed)
	if not GameData.progress_reset.is_connected(_on_progress_reset):
		GameData.progress_reset.connect(_on_progress_reset)
	if not GameData.team_changed.is_connected(refresh_leader):
		GameData.team_changed.connect(refresh_leader)
	if not GameData.roster_changed.is_connected(refresh_leader):
		GameData.roster_changed.connect(refresh_leader)
	if not GameData.creature_leveled_up.is_connected(_on_unit_changed):
		GameData.creature_leveled_up.connect(_on_unit_changed)
	if not GameData.creature_ascended.is_connected(_on_unit_changed):
		GameData.creature_ascended.connect(_on_unit_changed)
	if not Portraits.portrait_ready.is_connected(_on_portrait_ready):
		Portraits.portrait_ready.connect(_on_portrait_ready)


func _disconnect_signals() -> void:
	if GameData.currency_changed.is_connected(_on_currency_changed):
		GameData.currency_changed.disconnect(_on_currency_changed)
	if GameData.progress_reset.is_connected(_on_progress_reset):
		GameData.progress_reset.disconnect(_on_progress_reset)
	if GameData.team_changed.is_connected(refresh_leader):
		GameData.team_changed.disconnect(refresh_leader)
	if GameData.roster_changed.is_connected(refresh_leader):
		GameData.roster_changed.disconnect(refresh_leader)
	if GameData.creature_leveled_up.is_connected(_on_unit_changed):
		GameData.creature_leveled_up.disconnect(_on_unit_changed)
	if GameData.creature_ascended.is_connected(_on_unit_changed):
		GameData.creature_ascended.disconnect(_on_unit_changed)
	if Portraits.portrait_ready.is_connected(_on_portrait_ready):
		Portraits.portrait_ready.disconnect(_on_portrait_ready)
