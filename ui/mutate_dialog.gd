class_name MutateDialog
extends PanelContainer
## Modal dialog for mutating a creature with optional lock on one of two mutations.

signal mutated(uid: int, new_mut_name: String)
signal closed

const ICON_CHIP_SCENE: PackedScene = preload("res://ui/icon_chip.tscn")

var _uid: int = -1
var _lock_idx: int = -1
var _compact: bool = false
var _built: bool = false

var _safe_pad: MarginContainer
var _card: PanelContainer
var _name_lbl: Label
var _close_btn: Button
var _lock_hint: Label
var _empty_lbl: Label
var _slot_panels: Array[PanelContainer] = []
var _slot_chips: Array[IconChip] = []
var _slot_descs: Array[Label] = []
var _slot_locks: Array[Button] = []
var _result_lbl: Label
var _preview_lbl: Label
var _cost_row: CurrencyRow
var _short_lbl: Label
var _cancel_btn: Button
var _confirm_btn: Button


func _ready() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	_ensure_built()
	_sync_theme()
	_apply_compact_state()
	if not GameData.night_mode_changed.is_connected(_on_night_mode_changed):
		GameData.night_mode_changed.connect(_on_night_mode_changed)
	if not UiWindow.safe_margins_changed.is_connected(_on_safe_margins_changed):
		UiWindow.safe_margins_changed.connect(_on_safe_margins_changed)
	if not resized.is_connected(_apply_safe_layout):
		resized.connect(_apply_safe_layout)
	_apply_safe_layout()


func _exit_tree() -> void:
	if GameData.night_mode_changed.is_connected(_on_night_mode_changed):
		GameData.night_mode_changed.disconnect(_on_night_mode_changed)
	if UiWindow.safe_margins_changed.is_connected(_on_safe_margins_changed):
		UiWindow.safe_margins_changed.disconnect(_on_safe_margins_changed)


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
	_lock_idx = -1
	_result_lbl.visible = false
	_result_lbl.text = ""
	_apply_safe_layout()
	visible = true
	refresh_state()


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
	if visible:
		refresh_state()


func set_lock_index(idx: int) -> void:
	_ensure_built()
	var p: Dictionary = GameData.get_by_uid(_uid)
	var muts: Array = p.get("muts", [])
	if muts.size() >= 2 and (idx == 0 or idx == 1):
		_lock_idx = idx
	else:
		_lock_idx = -1
	refresh_state()


func get_lock_index() -> int:
	return _lock_idx


func refresh_state() -> void:
	_ensure_built()
	var p: Dictionary = GameData.get_by_uid(_uid)
	if p.is_empty():
		close_dialog()
		return
	var rar: int = clampi(int(p.get("rar", 1)), 1, 5)
	_name_lbl.theme_type_variation = StringName("NameLabelR%d" % rar)
	_name_lbl.text = GameData.display_name(p)

	var muts: Array = p.get("muts", [])
	var count: int = muts.size()
	if count < 2:
		_lock_idx = -1
	var two_muts: bool = count >= 2
	_lock_hint.visible = two_muts
	_empty_lbl.visible = count == 0

	var mut_icon: Texture2D = UiIcons.get_icon("mutation")
	for i in range(2):
		var has_slot: bool = i < count
		_slot_panels[i].visible = has_slot
		if not has_slot:
			continue
		var mid: String = str(muts[i])
		var md: Dictionary = GameData.get_mut(mid)
		var m_name: String = str(md.get("n", mid))
		var m_desc: String = str(md.get("d", ""))
		var tip: String = "%s — %s" % [m_name, m_desc] if not m_desc.is_empty() else m_name
		_slot_chips[i].setup(mut_icon, m_name, tip, &"ChipPanel")
		_slot_chips[i].set_clickable(true)
		_slot_descs[i].text = m_desc
		_slot_descs[i].visible = not _compact and not m_desc.is_empty()
		var locked: bool = two_muts and _lock_idx == i
		var lock_btn: Button = _slot_locks[i]
		lock_btn.visible = two_muts
		lock_btn.set_pressed_no_signal(locked)
		lock_btn.icon = UiIcons.get_icon("lock" if locked else "unlock")
		lock_btn.text = "Закреплено" if locked else "Закрепить"
		lock_btn.tooltip_text = (
			"Нажми, чтобы снять закрепление" if locked
			else "Закрепить эту мутацию при замене"
		)

	var prev: Dictionary = GameData.mutate_preview(p, _lock_idx)
	var mode: String = str(prev.get("mode", "add"))
	var cost: int = int(prev.get("cost", GameData.MUTATE_COST))
	var cur_id: String = str(prev.get("currency", GameData.MUTATE_CURRENCY))
	var can_afford: bool = bool(prev.get("can_afford", false))

	if mode == "add":
		_preview_lbl.text = "Добавится новая мутация"
	elif mode == "reroll_one":
		var keep_id: String = str(prev.get("keep", ""))
		var rep_arr: Array = prev.get("replace", [])
		var rep_id: String = str(rep_arr[0]) if not rep_arr.is_empty() else ""
		var keep_n: String = str(GameData.get_mut(keep_id).get("n", keep_id))
		var rep_n: String = str(GameData.get_mut(rep_id).get("n", rep_id))
		_preview_lbl.text = "«%s» останется, «%s» сменится" % [keep_n, rep_n]
	else:
		_preview_lbl.text = "Обе мутации сменятся"

	_cost_row.set_price({cur_id: cost})
	if can_afford:
		_short_lbl.visible = false
	else:
		_short_lbl.visible = true
		var need: int = maxi(0, cost - GameData.currency(cur_id))
		_short_lbl.text = "Не хватает %s" % CurrencyRow.format_amount(need)

	var cur_tex: Texture2D = UiKit.currency_icon(cur_id)
	_confirm_btn.icon = (
		cur_tex if cur_tex != null else UiIcons.get_icon(str(AfkRules.ICONS.get(cur_id, "crystal")))
	)
	_confirm_btn.disabled = not can_afford
	_confirm_btn.text = "Мутировать (%d)" % cost


func _ensure_built() -> void:
	if _built:
		return
	_built = true

	_safe_pad = MarginContainer.new()
	_safe_pad.name = "SafeArea"
	_safe_pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_safe_pad.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_safe_pad.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(_safe_pad)

	var center := CenterContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	center.mouse_filter = Control.MOUSE_FILTER_PASS
	_safe_pad.add_child(center)

	_card = PanelContainer.new()
	_card.name = "MutateCard"
	_card.theme_type_variation = &"CardPanel"
	_card.custom_minimum_size = Vector2(560.0, 0.0)
	center.add_child(_card)

	var vb := VBoxContainer.new()
	vb.name = "CardVBox"
	vb.add_theme_constant_override("separation", 12)
	_card.add_child(vb)

	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 10)
	vb.add_child(hdr)

	var hdr_icon := TextureRect.new()
	hdr_icon.custom_minimum_size = Vector2(26.0, 26.0)
	hdr_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hdr_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	hdr_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	hdr_icon.texture = UiIcons.get_icon("dna")
	hdr.add_child(hdr_icon)

	var hdr_titles := VBoxContainer.new()
	hdr_titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr_titles.add_theme_constant_override("separation", 2)
	hdr.add_child(hdr_titles)

	var title := Label.new()
	title.theme_type_variation = &"SubtitleLabel"
	title.text = "Мутация"
	hdr_titles.add_child(title)

	_name_lbl = Label.new()
	_name_lbl.theme_type_variation = &"NameLabelR1"
	_name_lbl.clip_text = true
	_name_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	hdr_titles.add_child(_name_lbl)

	_close_btn = Button.new()
	_close_btn.name = "MutateCloseBtn"
	_close_btn.theme_type_variation = &"IconButton"
	_close_btn.icon = UiIcons.get_icon("close")
	_close_btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_close_btn.tooltip_text = "Закрыть"
	_close_btn.pressed.connect(close_dialog)
	hdr.add_child(_close_btn)

	_lock_hint = Label.new()
	_lock_hint.theme_type_variation = &"DimLabel"
	_lock_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_lock_hint.text = "Можно закрепить одну мутацию, чтобы она не сменилась."
	vb.add_child(_lock_hint)

	_empty_lbl = Label.new()
	_empty_lbl.theme_type_variation = &"DimLabel"
	_empty_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_empty_lbl.text = "Мутаций пока нет — появится первая случайная мутация."
	vb.add_child(_empty_lbl)

	_slot_panels.clear()
	_slot_chips.clear()
	_slot_descs.clear()
	_slot_locks.clear()
	for i in range(2):
		var slot_panel := PanelContainer.new()
		slot_panel.name = "MutSlot%d" % i
		slot_panel.theme_type_variation = &"InnerPanel"
		vb.add_child(slot_panel)
		_slot_panels.append(slot_panel)

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		slot_panel.add_child(row)

		var info_vb := VBoxContainer.new()
		info_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info_vb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		info_vb.add_theme_constant_override("separation", 4)
		row.add_child(info_vb)

		var chip: IconChip = ICON_CHIP_SCENE.instantiate() as IconChip
		chip.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		info_vb.add_child(chip)
		_slot_chips.append(chip)

		var desc := Label.new()
		desc.theme_type_variation = &"DimLabel"
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		info_vb.add_child(desc)
		_slot_descs.append(desc)

		var lock_btn := Button.new()
		lock_btn.name = "LockBtn%d" % i
		lock_btn.theme_type_variation = &"ChipButton"
		lock_btn.toggle_mode = true
		lock_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		lock_btn.pressed.connect(_on_lock_toggled.bind(i))
		row.add_child(lock_btn)
		_slot_locks.append(lock_btn)

	_result_lbl = Label.new()
	_result_lbl.name = "MutateResultLabel"
	_result_lbl.theme_type_variation = &"SuccessLabel"
	_result_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_result_lbl.visible = false
	vb.add_child(_result_lbl)

	var prev_panel := PanelContainer.new()
	prev_panel.name = "PreviewPanel"
	prev_panel.theme_type_variation = &"InnerPanel"
	vb.add_child(prev_panel)

	var prev_vb := VBoxContainer.new()
	prev_vb.add_theme_constant_override("separation", 6)
	prev_panel.add_child(prev_vb)

	_preview_lbl = Label.new()
	_preview_lbl.name = "PreviewLabel"
	_preview_lbl.theme_type_variation = &"ChipLabel"
	_preview_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	prev_vb.add_child(_preview_lbl)

	var cost_line := HBoxContainer.new()
	cost_line.add_theme_constant_override("separation", 8)
	prev_vb.add_child(cost_line)

	var cost_title := Label.new()
	cost_title.theme_type_variation = &"DimLabel"
	cost_title.text = "Стоимость:"
	cost_line.add_child(cost_title)

	_cost_row = CurrencyRow.new()
	_cost_row.alignment = BoxContainer.ALIGNMENT_BEGIN
	_cost_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cost_line.add_child(_cost_row)

	_short_lbl = Label.new()
	_short_lbl.theme_type_variation = &"DangerLabel"
	_short_lbl.visible = false
	cost_line.add_child(_short_lbl)

	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 10)
	actions.alignment = BoxContainer.ALIGNMENT_END
	vb.add_child(actions)

	_cancel_btn = Button.new()
	_cancel_btn.name = "MutateCancelBtn"
	_cancel_btn.theme_type_variation = &"GhostButton"
	_cancel_btn.text = "Закрыть"
	_cancel_btn.pressed.connect(close_dialog)
	actions.add_child(_cancel_btn)

	_confirm_btn = Button.new()
	_confirm_btn.name = "MutateConfirmBtn"
	_confirm_btn.theme_type_variation = &"PrimaryButton"
	_confirm_btn.icon = UiIcons.get_icon(str(AfkRules.ICONS.get(GameData.MUTATE_CURRENCY, "crystal")))
	_confirm_btn.text = "Мутировать"
	_confirm_btn.pressed.connect(_on_confirm_pressed)
	actions.add_child(_confirm_btn)


func _on_safe_margins_changed(_m: Vector4i) -> void:
	_apply_safe_layout()


func _apply_safe_layout() -> void:
	if not _built:
		return
	var m: Vector4i = UiWindow.safe_margins
	if is_instance_valid(_safe_pad):
		_safe_pad.add_theme_constant_override("margin_left", m.x)
		_safe_pad.add_theme_constant_override("margin_top", m.y)
		_safe_pad.add_theme_constant_override("margin_right", m.z)
		_safe_pad.add_theme_constant_override("margin_bottom", m.w)
	var vp_w: float = get_viewport_rect().size.x
	var base_w: float = 500.0 if _compact else 560.0
	if vp_w > 0.0:
		var safe_w: float = maxf(280.0, vp_w - float(m.x + m.z))
		_card.custom_minimum_size = Vector2(minf(base_w, maxf(280.0, safe_w - 24.0)), 0.0)
	else:
		_card.custom_minimum_size = Vector2(base_w, 0.0)


func _apply_compact_state() -> void:
	var btn_h: float = float(UiTokens.TOUCH_MIN_COMPACT if _compact else UiTokens.TOUCH_MIN)
	_apply_safe_layout()
	_close_btn.custom_minimum_size = Vector2(btn_h, btn_h)
	_cancel_btn.custom_minimum_size = Vector2(120.0, btn_h)
	_confirm_btn.custom_minimum_size = Vector2(180.0, btn_h)
	for lock_btn in _slot_locks:
		lock_btn.custom_minimum_size = Vector2(148.0, btn_h)


func _on_lock_toggled(idx: int) -> void:
	_lock_idx = -1 if _lock_idx == idx else idx
	refresh_state()


func _on_confirm_pressed() -> void:
	var p: Dictionary = GameData.get_by_uid(_uid)
	if p.is_empty():
		return
	var before_muts: Array = p.get("muts", []).duplicate()
	var prev_count: int = before_muts.size()
	var used_lock: int = _lock_idx
	var new_name: String = GameData.mutate_existing(p, used_lock)
	if new_name.is_empty():
		refresh_state()
		return
	var after_muts: Array = p.get("muts", [])
	var changed_slots: Array[int] = []
	for i in range(after_muts.size()):
		if i >= prev_count or str(after_muts[i]) != str(before_muts[i]):
			changed_slots.append(i)
	if prev_count < 2 or used_lock < 0:
		_lock_idx = -1
	_result_lbl.text = "Получена мутация: %s" % new_name
	_result_lbl.visible = true
	refresh_state()
	for slot_i in changed_slots:
		if slot_i >= 0 and slot_i < _slot_chips.size():
			_pop_chip(_slot_chips[slot_i])
	mutated.emit(_uid, new_name)


func _pop_chip(chip: Control) -> void:
	if not is_instance_valid(chip):
		return
	chip.pivot_offset = chip.size * 0.5
	chip.scale = Vector2(0.72, 0.72)
	var tw: Tween = create_tween()
	tw.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(chip, "scale", Vector2(1.08, 1.08), 0.16)
	tw.tween_property(chip, "scale", Vector2.ONE, 0.12)
