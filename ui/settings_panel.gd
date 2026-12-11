class_name SettingsPanel
extends PanelContainer
## Modal settings panel (OverlayPanel + CardPanel) with persistence and 2-step reset confirmation.

signal closed
signal progress_reset_confirmed
signal tutorial_requested

var quality_btn: GraphicsSelector
var tutorial_button: Button

var _compact: bool = false
var _safe_margins: Vector4i = Vector4i.ZERO
var _safe_pad: MarginContainer
var _card: PanelContainer
var _scroll: ScrollContainer
var _rows_box: VBoxContainer
var _title_banner: PanelContainer
var _title_lbl: Label
var _close_btn: Button
var _speed_1_btn: Button
var _speed_2_btn: Button
var _speed_3_btn: Button
var _time_row: BoxContainer
var _time_buttons: Dictionary = {}
var _sound_chk: CheckButton
var _music_chk: CheckButton
var _fullscreen_row: HBoxContainer
var _fullscreen_chk: CheckButton
var _vibration_row: HBoxContainer
var _vibration_chk: CheckButton
var _shake_chk: CheckButton
var _battery_chk: CheckButton
var _models_3d_btn: Button
var _models_2d_btn: Button
var _quality_row: HBoxContainer
var _reset_btn: Button

var _confirm_overlay: PanelContainer
var _confirm_safe_pad: MarginContainer
var _confirm_card: PanelContainer
var _confirm_title: Label
var _confirm_body: Label
var _confirm_cancel_btn: Button
var _confirm_ok_btn: Button
var _confirm_step: int = 0


func _ready() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build_ui()
	if not Settings.changed.is_connected(_on_settings_changed):
		Settings.changed.connect(_on_settings_changed)
	if not resized.is_connected(_update_scroll_height):
		resized.connect(_update_scroll_height)
	_safe_margins = UiWindow.safe_margins
	_apply_safe_margins()
	sync_from_settings()
	_apply_compact()


func _exit_tree() -> void:
	if Settings.changed.is_connected(_on_settings_changed):
		Settings.changed.disconnect(_on_settings_changed)


func _gui_input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			if is_instance_valid(_confirm_overlay) and _confirm_overlay.visible:
				return
			if is_instance_valid(_card) and not _card.get_global_rect().has_point(mb.global_position):
				close_panel()
				accept_event()


func open_panel() -> void:
	_safe_margins = UiWindow.safe_margins
	_apply_safe_margins()
	sync_from_settings()
	_close_confirm()
	visible = true
	call_deferred("_update_scroll_height")


func close_panel() -> void:
	_close_confirm()
	if visible:
		visible = false
		closed.emit()


func is_confirm_open() -> bool:
	return is_instance_valid(_confirm_overlay) and _confirm_overlay.visible


func open_reset_confirm() -> void:
	_confirm_step = 1
	_confirm_title.text = "Сбросить прогресс?"
	_confirm_body.text = (
		"Весь прогресс, персонажи и пузи-крем будут удалены. "
		+ "Это действие нельзя отменить."
	)
	_confirm_ok_btn.text = "Продолжить"
	_confirm_overlay.visible = true


func handle_back() -> bool:
	if not visible:
		return false
	if is_confirm_open():
		_close_confirm()
		return true
	close_panel()
	return true


func set_compact(on: bool) -> void:
	if _compact == on:
		return
	_compact = on
	_apply_compact()
	call_deferred("_update_scroll_height")


func set_safe_margins(margins: Vector4i) -> void:
	_safe_margins = margins
	_apply_safe_margins()
	call_deferred("_update_scroll_height")


func sync_from_settings() -> void:
	if not is_instance_valid(_speed_1_btn):
		return
	var is_phone: bool = Platform.is_phone()
	var x3_open: bool = CampaignRules.speed_unlocked(3, GameData.campaign_cleared())
	_speed_1_btn.set_pressed_no_signal(Settings.battle_speed == 1)
	_speed_2_btn.set_pressed_no_signal(
		Settings.battle_speed == 2 or (Settings.battle_speed == 3 and not x3_open)
	)
	if is_instance_valid(_speed_3_btn):
		_speed_3_btn.disabled = not x3_open
		_speed_3_btn.set_pressed_no_signal(Settings.battle_speed == 3 and x3_open)
		_speed_3_btn.tooltip_text = "" if x3_open else "×3 откроется после главы 2"
	for mode: String in Settings.TIME_MODES:
		var button: Button = _time_buttons[mode]
		button.set_pressed_no_signal(Settings.time_mode == mode)
	_sound_chk.set_pressed_no_signal(Settings.sound)
	_music_chk.set_pressed_no_signal(Settings.music)
	_fullscreen_chk.set_pressed_no_signal(Settings.fullscreen)
	_vibration_chk.set_pressed_no_signal(Settings.vibration)
	_shake_chk.set_pressed_no_signal(Settings.reduce_shake)
	_battery_chk.set_pressed_no_signal(Settings.battery_saver)
	_models_3d_btn.set_pressed_no_signal(Settings.graphics_3d)
	_models_2d_btn.set_pressed_no_signal(not Settings.graphics_3d)
	if is_instance_valid(_fullscreen_row):
		_fullscreen_row.visible = not is_phone
	if is_instance_valid(quality_btn):
		quality_btn.sync_from_settings()
	if is_instance_valid(_quality_row):
		_quality_row.visible = Settings.graphics_3d


func _on_settings_changed(_key: String) -> void:
	sync_from_settings()


func _build_ui() -> void:
	var root_stack := Control.new()
	root_stack.set_anchors_preset(Control.PRESET_FULL_RECT)
	root_stack.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(root_stack)

	_safe_pad = MarginContainer.new()
	_safe_pad.name = "SafePad"
	_safe_pad.set_anchors_preset(Control.PRESET_FULL_RECT)
	_safe_pad.mouse_filter = Control.MOUSE_FILTER_PASS
	root_stack.add_child(_safe_pad)

	var center := CenterContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	center.mouse_filter = Control.MOUSE_FILTER_PASS
	_safe_pad.add_child(center)

	_card = PanelContainer.new()
	_card.name = "SettingsCard"
	_card.theme_type_variation = &"CardPanel"
	_card.custom_minimum_size = Vector2(540.0, 0.0)
	_card.mouse_filter = Control.MOUSE_FILTER_STOP
	center.add_child(_card)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", UiTokens.SP_2)
	_card.add_child(vb)

	# Header: kit plate_winged title banner + round gold close medallion
	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", UiTokens.SP_1)
	hdr.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_child(hdr)

	var left_pad := Control.new()
	left_pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hdr.add_child(left_pad)

	_title_banner = ThemeKit.make_title_banner("Настройки", "plate_winged", _compact)
	_title_lbl = _title_banner.get_node("BannerLabel") as Label
	hdr.add_child(_title_banner)

	var right_box := HBoxContainer.new()
	right_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_box.alignment = BoxContainer.ALIGNMENT_END
	hdr.add_child(right_box)

	_close_btn = Button.new()
	_close_btn.name = "CloseButton"
	_close_btn.theme_type_variation = &"MedallionButton"
	_close_btn.icon = UiIcons.get_icon("close")
	_close_btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_close_btn.expand_icon = true
	_close_btn.tooltip_text = "Закрыть"
	_close_btn.pressed.connect(close_panel)
	right_box.add_child(_close_btn)

	vb.add_child(HSeparator.new())

	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(_scroll)

	var scroll_pad := MarginContainer.new()
	scroll_pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll_pad.mouse_filter = Control.MOUSE_FILTER_PASS
	scroll_pad.add_theme_constant_override("margin_left", 6)
	scroll_pad.add_theme_constant_override("margin_right", 10)
	scroll_pad.add_theme_constant_override("margin_top", 4)
	scroll_pad.add_theme_constant_override("margin_bottom", 14)
	_scroll.add_child(scroll_pad)

	_rows_box = VBoxContainer.new()
	_rows_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rows_box.mouse_filter = Control.MOUSE_FILTER_PASS
	_rows_box.add_theme_constant_override("separation", 12)
	scroll_pad.add_child(_rows_box)

	_build_setting_rows()
	_build_confirm_overlay(root_stack)


func _build_setting_rows() -> void:
	_rows_box.add_child(_build_time_row())
	# 1) Battle speed x1 / x2 / x3
	var spd_pair := HBoxContainer.new()
	spd_pair.add_theme_constant_override("separation", UiTokens.SP_1)
	_speed_1_btn = _make_segment_btn("×1")
	_speed_2_btn = _make_segment_btn("×2")
	_speed_3_btn = _make_segment_btn("×3")
	_speed_1_btn.pressed.connect(func() -> void: Settings.set_battle_speed(1))
	_speed_2_btn.pressed.connect(func() -> void: Settings.set_battle_speed(2))
	_speed_3_btn.pressed.connect(func() -> void:
		if CampaignRules.speed_unlocked(3, GameData.campaign_cleared()):
			Settings.set_battle_speed(3)
	)
	spd_pair.add_child(_speed_1_btn)
	spd_pair.add_child(_speed_2_btn)
	spd_pair.add_child(_speed_3_btn)
	_rows_box.add_child(_make_row("speed", "Скорость боя", spd_pair))

	# 2) Sound
	_sound_chk = _make_check_btn()
	_sound_chk.toggled.connect(func(on: bool) -> void: Settings.set_sound(on))
	_rows_box.add_child(_make_row("sound", "Звук", _sound_chk))

	# 3) Music
	_music_chk = _make_check_btn()
	_music_chk.toggled.connect(func(on: bool) -> void: Settings.set_music(on))
	_rows_box.add_child(_make_row("music", "Музыка", _music_chk))

	# 4) Fullscreen (PC only)
	_fullscreen_chk = _make_check_btn()
	_fullscreen_chk.toggled.connect(func(on: bool) -> void: Settings.set_fullscreen(on))
	_fullscreen_row = _make_row("fullscreen", "Полный экран", _fullscreen_chk)
	_fullscreen_row.visible = not Platform.is_phone()
	_rows_box.add_child(_fullscreen_row)

	# 5) Vibration (phone only)
	_vibration_chk = _make_check_btn()
	_vibration_chk.toggled.connect(func(on: bool) -> void: Settings.set_vibration(on))
	_vibration_row = _make_row("vibration", "Вибрация", _vibration_chk)
	_vibration_chk.tooltip_text = "Вибрация телефона и геймпада"
	_rows_box.add_child(_vibration_row)

	# 6) Reduce shake
	_shake_chk = _make_check_btn()
	_shake_chk.toggled.connect(func(on: bool) -> void: Settings.set_reduce_shake(on))
	_rows_box.add_child(_make_row("shake", "Меньше тряски", _shake_chk))

	# 7) Battery saver (every platform)
	_battery_chk = _make_check_btn()
	_battery_chk.name = "BatterySaverCheck"
	_battery_chk.toggled.connect(func(on: bool) -> void: Settings.set_battery_saver(on))
	_rows_box.add_child(
		_make_row_with_hint(
			"battery",
			"Экономия батареи",
			"Плавность чуть ниже, заряд держится дольше",
			_battery_chk
		)
	)

	# 7) Models: Объёмные | Плоские
	var mod_pair := HBoxContainer.new()
	mod_pair.add_theme_constant_override("separation", UiTokens.SP_1)
	_models_3d_btn = _make_segment_btn("Объёмные")
	_models_2d_btn = _make_segment_btn("Плоские")
	_models_3d_btn.pressed.connect(func() -> void: Settings.set_graphics_3d(true))
	_models_2d_btn.pressed.connect(func() -> void: Settings.set_graphics_3d(false))
	mod_pair.add_child(_models_3d_btn)
	mod_pair.add_child(_models_2d_btn)
	_rows_box.add_child(_make_row("model", "Модели", mod_pair))

	# 8) Graphics quality (visible in 3D)
	quality_btn = GraphicsSelector.new()
	quality_btn.name = "GraphicsSelector"
	quality_btn.set_show_prefix(false)
	_quality_row = _make_row("art", "Графика", quality_btn)
	_rows_box.add_child(_quality_row)

	_rows_box.add_child(HSeparator.new())
	tutorial_button = Button.new()
	tutorial_button.name = "RestartTutorialButton"
	tutorial_button.text = "Пройти снова"
	tutorial_button.theme_type_variation = &"GhostButton"
	tutorial_button.pressed.connect(_restart_tutorial)
	_rows_box.add_child(_make_row("info", "Обучение", tutorial_button))

	# 9) Reset progress
	_reset_btn = Button.new()
	_reset_btn.name = "ResetProgressButton"
	_reset_btn.theme_type_variation = &"DangerButton"
	_reset_btn.text = "Сбросить прогресс"
	_reset_btn.icon = UiIcons.get_icon("reset")
	_reset_btn.expand_icon = true
	_reset_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_reset_btn.mouse_filter = Control.MOUSE_FILTER_PASS
	_reset_btn.pressed.connect(open_reset_confirm)
	_rows_box.add_child(_reset_btn)


func _restart_tutorial() -> void:
	GameData.restart_tutorial()
	close_panel()
	tutorial_requested.emit()


func _build_confirm_overlay(parent_stack: Control) -> void:
	_confirm_overlay = PanelContainer.new()
	_confirm_overlay.name = "ResetConfirmOverlay"
	_confirm_overlay.theme_type_variation = &"OverlayPanel"
	_confirm_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_confirm_overlay.visible = false
	_confirm_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	parent_stack.add_child(_confirm_overlay)

	_confirm_safe_pad = MarginContainer.new()
	_confirm_safe_pad.name = "ConfirmSafePad"
	_confirm_safe_pad.set_anchors_preset(Control.PRESET_FULL_RECT)
	_confirm_overlay.add_child(_confirm_safe_pad)

	var center := CenterContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_confirm_safe_pad.add_child(center)

	_confirm_card = PanelContainer.new()
	_confirm_card.theme_type_variation = &"CardPanel"
	_confirm_card.custom_minimum_size = Vector2(440.0, 0.0)
	center.add_child(_confirm_card)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", UiTokens.SP_2)
	_confirm_card.add_child(vb)

	var confirm_banner: PanelContainer = ThemeKit.make_title_banner(
		"Сбросить прогресс?", "ribbon", _compact
	)
	vb.add_child(confirm_banner)
	_confirm_title = confirm_banner.get_node("BannerLabel") as Label

	_confirm_body = Label.new()
	_confirm_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_confirm_body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(_confirm_body)

	var btns := HBoxContainer.new()
	btns.add_theme_constant_override("separation", 12)
	btns.alignment = BoxContainer.ALIGNMENT_END
	vb.add_child(btns)

	_confirm_cancel_btn = Button.new()
	_confirm_cancel_btn.name = "ConfirmCancelButton"
	_confirm_cancel_btn.theme_type_variation = &"GhostButton"
	_confirm_cancel_btn.text = "Отмена"
	_confirm_cancel_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_confirm_cancel_btn.pressed.connect(_close_confirm)
	btns.add_child(_confirm_cancel_btn)

	_confirm_ok_btn = Button.new()
	_confirm_ok_btn.name = "ConfirmOkButton"
	_confirm_ok_btn.theme_type_variation = &"DangerButton"
	_confirm_ok_btn.text = "Продолжить"
	_confirm_ok_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_confirm_ok_btn.pressed.connect(_on_confirm_ok)
	btns.add_child(_confirm_ok_btn)


func _on_confirm_ok() -> void:
	if _confirm_step == 1:
		_confirm_step = 2
		_confirm_title.text = "Точно сбросить?"
		_confirm_body.text = "Последнее подтверждение: начать игру заново с нуля?"
		_confirm_ok_btn.text = "Сбросить всё"
		return
	if _confirm_step == 2:
		_close_confirm()
		close_panel()
		GameData.reset_progress()
		progress_reset_confirmed.emit()


func _close_confirm() -> void:
	_confirm_step = 0
	if is_instance_valid(_confirm_overlay):
		_confirm_overlay.visible = false


func _build_time_row() -> BoxContainer:
	_time_row = BoxContainer.new()
	_time_row.name = "TimeOfDayRow"
	var header: HBoxContainer = _make_row("hourglass", "Время суток", null)
	header.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_time_row.add_child(header)
	var options := HBoxContainer.new()
	options.size_flags_horizontal = Control.SIZE_SHRINK_END
	var group := ButtonGroup.new()
	var labels: Array[String] = ["Авто", "День", "Ночь"]
	for i: int in Settings.TIME_MODES.size():
		var mode: String = Settings.TIME_MODES[i]
		var button: Button = _make_segment_btn(labels[i])
		button.button_group = group
		button.pressed.connect(Settings.set_value.bind("time_mode", mode))
		_time_buttons[mode] = button
		options.add_child(button)
	_time_row.add_child(options)
	return _time_row


func _make_row(icon_id: String, text: String, right_ctrl: Control) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.add_child(_make_icon_rect(icon_id, 24.0))

	var lbl := Label.new()
	lbl.text = text
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(lbl)

	if right_ctrl != null:
		row.add_child(right_ctrl)
	return row


func _make_row_with_hint(
	icon_id: String, text: String, hint: String, right_ctrl: Control
) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.add_child(_make_icon_rect(icon_id, 24.0))

	var text_box := VBoxContainer.new()
	text_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	text_box.add_theme_constant_override("separation", 2)
	row.add_child(text_box)

	var lbl := Label.new()
	lbl.text = text
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	text_box.add_child(lbl)

	var hint_lbl := Label.new()
	hint_lbl.text = hint
	hint_lbl.theme_type_variation = &"DimLabel"
	hint_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text_box.add_child(hint_lbl)

	row.add_child(right_ctrl)
	return row


func _make_icon_rect(icon_id: String, px: float) -> TextureRect:
	var tr := TextureRect.new()
	tr.texture = UiIcons.get_icon(icon_id)
	tr.custom_minimum_size = Vector2(px, px)
	tr.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return tr


func _make_segment_btn(label: String) -> Button:
	var b := Button.new()
	b.text = label
	b.theme_type_variation = &"SegmentButton"
	b.toggle_mode = true
	b.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
	b.mouse_filter = Control.MOUSE_FILTER_PASS
	return b


func _make_check_btn() -> CheckButton:
	var c := CheckButton.new()
	c.text = ""
	c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	c.mouse_filter = Control.MOUSE_FILTER_PASS
	return c


func _apply_safe_margins() -> void:
	for pad: MarginContainer in [_safe_pad, _confirm_safe_pad]:
		if not is_instance_valid(pad):
			continue
		pad.add_theme_constant_override("margin_left", _safe_margins.x)
		pad.add_theme_constant_override("margin_top", _safe_margins.y)
		pad.add_theme_constant_override("margin_right", _safe_margins.z)
		pad.add_theme_constant_override("margin_bottom", _safe_margins.w)


func _apply_compact() -> void:
	if not is_instance_valid(_close_btn):
		return
	var h: float = float(UiTokens.TOUCH_MIN_COMPACT if _compact else UiTokens.TOUCH_MIN)
	if is_instance_valid(_title_lbl):
		_title_lbl.theme_type_variation = (
			&"BannerTitleCompactLabel" if _compact else &"BannerTitleLabel"
		)
	if is_instance_valid(_confirm_title):
		_confirm_title.theme_type_variation = (
			&"BannerTitleCompactLabel" if _compact else &"BannerTitleLabel"
		)
	_close_btn.custom_minimum_size = Vector2(h, h)
	_speed_1_btn.custom_minimum_size = Vector2(68.0, h)
	_speed_2_btn.custom_minimum_size = Vector2(68.0, h)
	if is_instance_valid(_speed_3_btn):
		_speed_3_btn.custom_minimum_size = Vector2(68.0, h)
	for button: Button in _time_buttons.values():
		button.custom_minimum_size = Vector2(74.0, h)
	_models_3d_btn.custom_minimum_size = Vector2(116.0, h)
	_models_2d_btn.custom_minimum_size = Vector2(116.0, h)
	var chks: Array[CheckButton] = [
		_sound_chk, _music_chk, _fullscreen_chk, _vibration_chk, _shake_chk, _battery_chk
	]
	for chk: CheckButton in chks:
		chk.custom_minimum_size = Vector2(68.0, h)
	_reset_btn.custom_minimum_size = Vector2(0.0, h)
	tutorial_button.custom_minimum_size = Vector2(160.0, h)
	_confirm_cancel_btn.custom_minimum_size = Vector2(0.0, h)
	_confirm_ok_btn.custom_minimum_size = Vector2(0.0, h)
	if is_instance_valid(quality_btn):
		quality_btn.set_compact(_compact)
	var vp: Viewport = get_viewport()
	var max_card_w: float = 540.0
	var max_confirm_w: float = 440.0
	if vp != null:
		var avail_w: float = vp.get_visible_rect().size.x - float(_safe_margins.x + _safe_margins.z)
		max_card_w = minf(540.0, maxf(320.0, avail_w - 32.0))
		max_confirm_w = minf(440.0, maxf(300.0, avail_w - 32.0))
	_card.custom_minimum_size = Vector2(max_card_w, 0.0)
	if is_instance_valid(_confirm_card):
		_confirm_card.custom_minimum_size = Vector2(max_confirm_w, 0.0)


func _update_scroll_height() -> void:
	if not is_instance_valid(_scroll) or not is_instance_valid(_rows_box):
		return
	var vp: Viewport = get_viewport()
	if vp == null:
		return
	var vp_sz: Vector2 = vp.get_visible_rect().size
	var avail_w: float = vp_sz.x - float(_safe_margins.x + _safe_margins.z)
	_time_row.vertical = avail_w < 445.0
	var avail_vp_h: float = vp_sz.y - float(_safe_margins.y + _safe_margins.w)
	var max_card_w: float = minf(540.0, maxf(320.0, avail_w - 32.0))
	_card.custom_minimum_size = Vector2(max_card_w, 0.0)
	if is_instance_valid(_confirm_card):
		_confirm_card.custom_minimum_size = Vector2(minf(440.0, maxf(300.0, avail_w - 32.0)), 0.0)
	var rows_h: float = _rows_box.get_combined_minimum_size().y + 22.0
	var avail_h: float = maxf(120.0, avail_vp_h - 160.0)
	_scroll.custom_minimum_size = Vector2(0.0, minf(rows_h, avail_h))
