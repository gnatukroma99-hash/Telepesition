class_name QuitDialog
extends PanelContainer
## Modal exit confirmation («Выйти?») matching SettingsPanel confirm overlay in both themes.

signal quit_confirmed
signal canceled

var _compact: bool = false
var _safe_margins: Vector4i = Vector4i.ZERO
var _safe_pad: MarginContainer
var _card: PanelContainer
var _title_lbl: Label
var _stay_btn: Button
var _quit_btn: Button


func _ready() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build_ui()
	if not resized.is_connected(_update_layout):
		resized.connect(_update_layout)
	_safe_margins = UiWindow.safe_margins
	_apply_safe_margins()
	_apply_compact()


func _gui_input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			if is_instance_valid(_card) and not _card.get_global_rect().has_point(mb.global_position):
				close_dialog()
				accept_event()


func open_dialog() -> void:
	_safe_margins = UiWindow.safe_margins
	_apply_safe_margins()
	_apply_compact()
	visible = true
	if is_instance_valid(_stay_btn):
		_stay_btn.grab_focus()


func close_dialog() -> void:
	if not visible:
		return
	visible = false
	canceled.emit()


func handle_back() -> bool:
	if not visible:
		return false
	close_dialog()
	return true


func set_compact(on: bool) -> void:
	if _compact == on:
		return
	_compact = on
	_apply_compact()


func set_safe_margins(margins: Vector4i) -> void:
	_safe_margins = margins
	_apply_safe_margins()
	_update_layout()


func get_stay_button() -> Button:
	return _stay_btn


func get_quit_button() -> Button:
	return _quit_btn


func get_card() -> PanelContainer:
	return _card


func _build_ui() -> void:
	_safe_pad = MarginContainer.new()
	_safe_pad.name = "SafePad"
	_safe_pad.set_anchors_preset(Control.PRESET_FULL_RECT)
	_safe_pad.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(_safe_pad)

	var center := CenterContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	center.mouse_filter = Control.MOUSE_FILTER_PASS
	_safe_pad.add_child(center)

	_card = PanelContainer.new()
	_card.name = "QuitCard"
	_card.theme_type_variation = &"CardPanel"
	_card.custom_minimum_size = Vector2(440.0, 0.0)
	_card.mouse_filter = Control.MOUSE_FILTER_STOP
	center.add_child(_card)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", UiTokens.SP_2)
	_card.add_child(vb)

	var banner: PanelContainer = ThemeKit.make_title_banner("Выйти?", "plate_winged", _compact)
	vb.add_child(banner)
	_title_lbl = banner.get_node("BannerLabel") as Label
	_title_lbl.name = "TitleLabel"

	var body := Label.new()
	body.name = "BodyLabel"
	body.text = "Весь прогресс будет сохранён."
	body.theme_type_variation = &"DimLabel"
	body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(body)

	var btns := HBoxContainer.new()
	btns.add_theme_constant_override("separation", 12)
	btns.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_child(btns)

	_stay_btn = Button.new()
	_stay_btn.name = "StayButton"
	_stay_btn.text = "Остаться"
	_stay_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_stay_btn.pressed.connect(close_dialog)
	btns.add_child(_stay_btn)

	_quit_btn = Button.new()
	_quit_btn.name = "QuitButton"
	_quit_btn.theme_type_variation = &"DangerButton"
	_quit_btn.text = "Выйти"
	_quit_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_quit_btn.pressed.connect(_on_quit_pressed)
	btns.add_child(_quit_btn)


func _on_quit_pressed() -> void:
	visible = false
	quit_confirmed.emit()


func _apply_safe_margins() -> void:
	if not is_instance_valid(_safe_pad):
		return
	_safe_pad.add_theme_constant_override("margin_left", _safe_margins.x)
	_safe_pad.add_theme_constant_override("margin_top", _safe_margins.y)
	_safe_pad.add_theme_constant_override("margin_right", _safe_margins.z)
	_safe_pad.add_theme_constant_override("margin_bottom", _safe_margins.w)


func _apply_compact() -> void:
	if not is_instance_valid(_stay_btn):
		return
	if is_instance_valid(_title_lbl):
		_title_lbl.theme_type_variation = (
			&"BannerTitleCompactLabel" if _compact else &"BannerTitleLabel"
		)
	var h: float = float(UiTokens.TOUCH_MIN_COMPACT if _compact else UiTokens.TOUCH_MIN)
	_stay_btn.custom_minimum_size = Vector2(140.0, h)
	_quit_btn.custom_minimum_size = Vector2(140.0, h)
	_update_layout()


func _update_layout() -> void:
	if not is_instance_valid(_card):
		return
	var vp: Viewport = get_viewport()
	var max_card_w: float = 440.0
	if vp != null:
		var avail_w: float = vp.get_visible_rect().size.x - float(_safe_margins.x + _safe_margins.z)
		max_card_w = minf(440.0, maxf(300.0, avail_w - 32.0))
	_card.custom_minimum_size = Vector2(max_card_w, 0.0)
