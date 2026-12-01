class_name RenameDialog
extends PanelContainer
## Modal dialog to give a creature a custom nickname (up to GameData.NICK_MAX chars)
## or reset back to its original species name.

signal nick_confirmed(uid: int)
signal closed

var _uid: int = -1
var _orig_name: String = ""
var _compact: bool = false
var _built: bool = false

var _card: PanelContainer
var _close_btn: Button
var _orig_lbl: Label
var _input: LineEdit
var _counter_lbl: Label
var _reset_btn: Button
var _cancel_btn: Button
var _save_btn: Button


func _ready() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	_ensure_built()
	_sync_theme()
	_apply_compact_state()
	if not GameData.night_mode_changed.is_connected(_on_night_mode_changed):
		GameData.night_mode_changed.connect(_on_night_mode_changed)


func _exit_tree() -> void:
	if GameData.night_mode_changed.is_connected(_on_night_mode_changed):
		GameData.night_mode_changed.disconnect(_on_night_mode_changed)


func _sync_theme() -> void:
	var th: Theme = null
	var tree: SceneTree = get_tree()
	if tree != null and tree.root != null and tree.root.theme != null:
		th = tree.root.theme
	else:
		th = UiWindow.get_theme_for_mode(GameData.night_mode)
	if th != null:
		theme = th


func _on_night_mode_changed(_is_night: bool) -> void:
	_sync_theme()


func _gui_input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			if is_instance_valid(_card) and not _card.get_global_rect().has_point(mb.global_position):
				close_dialog()
				accept_event()


func open_for(p: Dictionary) -> void:
	_ensure_built()
	if p.is_empty():
		return
	_sync_theme()
	_uid = int(p.get("uid", -1))
	_orig_name = str(p.get("name", ""))
	var cur_nick: String = str(p.get("nick", ""))
	_orig_lbl.text = "Исходное имя: %s" % _orig_name
	_input.placeholder_text = _orig_name
	_input.max_length = GameData.NICK_MAX
	_input.text = cur_nick
	_update_counter(cur_nick)
	_reset_btn.disabled = cur_nick.strip_edges().is_empty()
	visible = true
	_input.grab_focus()
	_input.caret_column = _input.text.length()


func close_dialog() -> void:
	if visible:
		visible = false
		closed.emit()


func handle_back() -> bool:
	if not visible:
		return false
	close_dialog()
	return true


func set_compact(on: bool) -> void:
	_compact = on
	_ensure_built()
	_apply_compact_state()


func _ensure_built() -> void:
	if _built:
		return
	_built = true

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(center)

	_card = PanelContainer.new()
	_card.name = "RenameCard"
	_card.theme_type_variation = &"CardPanel"
	_card.custom_minimum_size = Vector2(500.0, 0.0)
	center.add_child(_card)

	var vb := VBoxContainer.new()
	vb.name = "CardVBox"
	vb.add_theme_constant_override("separation", 12)
	_card.add_child(vb)

	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 10)
	vb.add_child(hdr)

	var hdr_icon := TextureRect.new()
	hdr_icon.custom_minimum_size = Vector2(24.0, 24.0)
	hdr_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hdr_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	hdr_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	hdr_icon.texture = UiIcons.get_icon("rename")
	hdr.add_child(hdr_icon)

	var title := Label.new()
	title.theme_type_variation = &"SubtitleLabel"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.text = "Переименовать"
	hdr.add_child(title)

	_close_btn = Button.new()
	_close_btn.name = "RenameCloseBtn"
	_close_btn.theme_type_variation = &"IconButton"
	_close_btn.icon = UiIcons.get_icon("close")
	_close_btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_close_btn.tooltip_text = "Закрыть"
	_close_btn.pressed.connect(close_dialog)
	hdr.add_child(_close_btn)

	_orig_lbl = Label.new()
	_orig_lbl.theme_type_variation = &"DimLabel"
	_orig_lbl.clip_text = true
	_orig_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	vb.add_child(_orig_lbl)

	_input = LineEdit.new()
	_input.name = "NickInput"
	_input.max_length = GameData.NICK_MAX
	_input.clear_button_enabled = true
	_input.text_changed.connect(_on_text_changed)
	_input.text_submitted.connect(_on_text_submitted)
	vb.add_child(_input)

	var hint_row := HBoxContainer.new()
	hint_row.add_theme_constant_override("separation", 8)
	vb.add_child(hint_row)

	var rule_lbl := Label.new()
	rule_lbl.theme_type_variation = &"DimLabel"
	rule_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rule_lbl.text = "Оставь пустым, чтобы вернуть исходное имя."
	rule_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint_row.add_child(rule_lbl)

	_counter_lbl = Label.new()
	_counter_lbl.theme_type_variation = &"DimLabel"
	_counter_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hint_row.add_child(_counter_lbl)

	var actions := HFlowContainer.new()
	actions.add_theme_constant_override("h_separation", 8)
	actions.add_theme_constant_override("v_separation", 8)
	actions.alignment = FlowContainer.ALIGNMENT_END
	vb.add_child(actions)

	_reset_btn = Button.new()
	_reset_btn.name = "ResetNameBtn"
	_reset_btn.theme_type_variation = &"GhostButton"
	_reset_btn.icon = UiIcons.get_icon("retry")
	_reset_btn.text = "Вернуть имя"
	_reset_btn.pressed.connect(_on_reset_pressed)
	actions.add_child(_reset_btn)

	_cancel_btn = Button.new()
	_cancel_btn.name = "RenameCancelBtn"
	_cancel_btn.theme_type_variation = &"GhostButton"
	_cancel_btn.text = "Отмена"
	_cancel_btn.pressed.connect(close_dialog)
	actions.add_child(_cancel_btn)

	_save_btn = Button.new()
	_save_btn.name = "RenameSaveBtn"
	_save_btn.theme_type_variation = &"PrimaryButton"
	_save_btn.icon = UiIcons.get_icon("check")
	_save_btn.text = "Сохранить"
	_save_btn.pressed.connect(_on_save_pressed)
	actions.add_child(_save_btn)


func _apply_compact_state() -> void:
	var btn_h: float = float(UiTokens.TOUCH_MIN_COMPACT if _compact else UiTokens.TOUCH_MIN)
	_card.custom_minimum_size = Vector2(460.0 if _compact else 520.0, 0.0)
	_close_btn.custom_minimum_size = Vector2(btn_h, btn_h)
	_input.custom_minimum_size = Vector2(0.0, btn_h)
	_reset_btn.custom_minimum_size = Vector2(140.0, btn_h)
	_cancel_btn.custom_minimum_size = Vector2(110.0, btn_h)
	_save_btn.custom_minimum_size = Vector2(140.0, btn_h)


func _update_counter(txt: String) -> void:
	_counter_lbl.text = "%d / %d" % [txt.length(), GameData.NICK_MAX]


func _on_text_changed(new_text: String) -> void:
	_update_counter(new_text)
	var p: Dictionary = GameData.get_by_uid(_uid)
	var has_nick: bool = not str(p.get("nick", "")).strip_edges().is_empty()
	_reset_btn.disabled = (not has_nick) and new_text.strip_edges().is_empty()


func _on_text_submitted(_new_text: String) -> void:
	_on_save_pressed()


func _on_save_pressed() -> void:
	if _uid < 0:
		close_dialog()
		return
	var ok: bool = GameData.rename(_uid, _input.text)
	close_dialog()
	if ok:
		nick_confirmed.emit(_uid)


func _on_reset_pressed() -> void:
	if _uid < 0:
		close_dialog()
		return
	var ok: bool = GameData.rename(_uid, "")
	close_dialog()
	if ok:
		nick_confirmed.emit(_uid)
