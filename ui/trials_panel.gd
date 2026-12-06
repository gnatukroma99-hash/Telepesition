class_name TrialsPanel
extends PanelContainer
## Modal overlay listing the 5 Arena trials (pooled TrialRow list).
## Picking an unlocked trial emits trial_selected(idx) and closes.

signal trial_selected(trial_idx: int)
signal closed

const TRIAL_ROW_SCENE: PackedScene = preload("res://ui/trial_row.tscn")

var _compact: bool = false
var _selected_trial_idx: int = -1
var _safe_pad: MarginContainer
var _card: PanelContainer
var _title_lbl: Label
var _progress_lbl: Label
var _close_btn: Button
var _scroll: ScrollContainer
var _rows_box: VBoxContainer
var _trial_rows: Array[TrialRow] = []


func _ready() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build_ui()
	var vp: Viewport = get_viewport()
	if vp != null and not vp.size_changed.is_connected(_sync_layout):
		vp.size_changed.connect(_sync_layout)
	if not UiWindow.safe_margins_changed.is_connected(_on_safe_margins_changed):
		UiWindow.safe_margins_changed.connect(_on_safe_margins_changed)
	_apply_safe_margins(UiWindow.safe_margins)
	_apply_compact()
	_sync_layout()


func _exit_tree() -> void:
	var vp: Viewport = get_viewport()
	if vp != null and vp.size_changed.is_connected(_sync_layout):
		vp.size_changed.disconnect(_sync_layout)
	if UiWindow.safe_margins_changed.is_connected(_on_safe_margins_changed):
		UiWindow.safe_margins_changed.disconnect(_on_safe_margins_changed)


func _gui_input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			if is_instance_valid(_card) and not _card.get_global_rect().has_point(mb.global_position):
				close_panel()
				accept_event()


func open_panel(selected_idx: int = -1) -> void:
	_selected_trial_idx = selected_idx
	refresh()
	visible = true
	_sync_layout()
	call_deferred("_sync_layout")


func close_panel() -> void:
	if visible:
		visible = false
		closed.emit()


func handle_back() -> bool:
	if not visible:
		return false
	close_panel()
	return true


func set_compact(on: bool) -> void:
	if _compact == on:
		return
	_compact = on
	_apply_compact()
	if visible:
		refresh()
		call_deferred("_sync_layout")


func refresh() -> void:
	if not is_instance_valid(_rows_box):
		return
	_ensure_rows()
	var total: int = GameData.TRIALS.size()
	var done_count: int = 0
	for i in range(total):
		var tr_cfg: Dictionary = GameData.TRIALS[i]
		var sup_key: String = str(tr_cfg["key"])
		var sup_cfg: Dictionary = GameData.SUPREME_LEGENDS.get(sup_key, {})
		var leg_name: String = str(sup_cfg.get("name", sup_key))
		var is_done: bool = i in GameData.trials_done
		if is_done:
			done_count += 1
		_trial_rows[i].set_compact(_compact)
		_trial_rows[i].bind({
			"index": i,
			"name": leg_name,
			"lvl": int(tr_cfg["lvl"]),
			"reward": int(tr_cfg["reward"]),
			"done": is_done,
			"open": GameData.trial_unlocked(i),
			"selected": i == _selected_trial_idx,
			"stars": GameData.trial_stars(i),
		})
	if is_instance_valid(_progress_lbl):
		_progress_lbl.text = "Пройдено: %d / %d" % [done_count, total]


func _ensure_rows() -> void:
	var need: int = GameData.TRIALS.size()
	while _trial_rows.size() < need:
		var row: TrialRow = TRIAL_ROW_SCENE.instantiate() as TrialRow
		row.set_compact(_compact)
		row.start_pressed.connect(_on_row_selected)
		_rows_box.add_child(row)
		_trial_rows.append(row)


func _on_row_selected(idx: int) -> void:
	close_panel()
	trial_selected.emit(idx)


func _build_ui() -> void:
	_safe_pad = MarginContainer.new()
	_safe_pad.name = "SafeArea"
	_safe_pad.set_anchors_preset(Control.PRESET_FULL_RECT)
	_safe_pad.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(_safe_pad)

	var center := CenterContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	center.mouse_filter = Control.MOUSE_FILTER_PASS
	_safe_pad.add_child(center)

	_card = PanelContainer.new()
	_card.name = "TrialsCard"
	_card.theme_type_variation = &"CardPanel"
	_card.custom_minimum_size = Vector2(720.0, 0.0)
	_card.mouse_filter = Control.MOUSE_FILTER_STOP
	center.add_child(_card)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	_card.add_child(vb)

	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 10)
	vb.add_child(hdr)

	var icon_rect := TextureRect.new()
	icon_rect.texture = UiIcons.get_icon("trophy")
	icon_rect.custom_minimum_size = Vector2(28.0, 28.0)
	icon_rect.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hdr.add_child(icon_rect)

	_title_lbl = Label.new()
	_title_lbl.text = "Испытания Высших легенд"
	_title_lbl.theme_type_variation = &"TitleLabel"
	_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_title_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	hdr.add_child(_title_lbl)

	var prog_chip := PanelContainer.new()
	prog_chip.theme_type_variation = &"ChipPanel"
	prog_chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hdr.add_child(prog_chip)

	_progress_lbl = Label.new()
	_progress_lbl.theme_type_variation = &"ChipLabel"
	_progress_lbl.text = "Пройдено: 0 / 5"
	prog_chip.add_child(_progress_lbl)

	_close_btn = Button.new()
	_close_btn.name = "TrialsCloseButton"
	_close_btn.theme_type_variation = &"IconButton"
	_close_btn.icon = UiIcons.get_icon("close")
	_close_btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_close_btn.expand_icon = true
	_close_btn.tooltip_text = "Закрыть"
	_close_btn.pressed.connect(close_panel)
	hdr.add_child(_close_btn)

	var sub_lbl := Label.new()
	sub_lbl.theme_type_variation = &"DimLabel"
	sub_lbl.text = (
		"Выбери испытание, чтобы сразиться с Высшей легендой "
		+ "и получить награду за первую победу."
	)
	sub_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(sub_lbl)

	vb.add_child(HSeparator.new())

	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(_scroll)

	var scroll_pad := MarginContainer.new()
	scroll_pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll_pad.add_theme_constant_override("margin_left", 4)
	scroll_pad.add_theme_constant_override("margin_right", 8)
	scroll_pad.add_theme_constant_override("margin_top", 4)
	scroll_pad.add_theme_constant_override("margin_bottom", 8)
	_scroll.add_child(scroll_pad)

	_rows_box = VBoxContainer.new()
	_rows_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rows_box.add_theme_constant_override("separation", 10)
	scroll_pad.add_child(_rows_box)


func _apply_compact() -> void:
	if not is_instance_valid(_close_btn):
		return
	var h: float = float(UiTokens.TOUCH_MIN_COMPACT if _compact else UiTokens.TOUCH_MIN)
	_close_btn.custom_minimum_size = Vector2(h, h)
	_title_lbl.theme_type_variation = &"SubtitleLabel" if _compact else &"TitleLabel"
	for row: TrialRow in _trial_rows:
		row.set_compact(_compact)


func _on_safe_margins_changed(m: Vector4i) -> void:
	_apply_safe_margins(m)
	_sync_layout()


func _apply_safe_margins(m: Vector4i) -> void:
	if not is_instance_valid(_safe_pad):
		return
	_safe_pad.add_theme_constant_override("margin_left", m.x)
	_safe_pad.add_theme_constant_override("margin_top", m.y)
	_safe_pad.add_theme_constant_override("margin_right", m.z)
	_safe_pad.add_theme_constant_override("margin_bottom", m.w)


func _sync_layout() -> void:
	var vp: Viewport = get_viewport()
	if vp == null:
		return
	var vp_sz: Vector2 = vp.get_visible_rect().size
	if vp_sz.x <= 0.0 or vp_sz.y <= 0.0:
		return
	if not is_instance_valid(_card) or not is_instance_valid(_scroll):
		return
	var m: Vector4i = UiWindow.safe_margins
	var safe_w: float = maxf(280.0, vp_sz.x - float(m.x + m.z))
	var safe_h: float = maxf(200.0, vp_sz.y - float(m.y + m.w))
	var target_w: float = 780.0 if not _compact else 740.0
	var max_card_w: float = minf(target_w, maxf(280.0, safe_w - 32.0))
	_card.custom_minimum_size = Vector2(max_card_w, 0.0)
	var rows_h: float = _rows_box.get_combined_minimum_size().y + 16.0
	var chrome: float = _card.get_combined_minimum_size().y - _scroll.get_combined_minimum_size().y
	var avail_h: float = maxf(72.0, safe_h - chrome - 32.0)
	_scroll.custom_minimum_size = Vector2(0.0, minf(rows_h, avail_h))
