class_name AscendOverlay
extends PanelContainer
## R08 Ascension modal overlay: Material & Fodder slots on the left, current pet card in the
## middle, next-star preview card on the right, «Вознести» + «Вознести лучшего» at the bottom.

signal ascended(uid: int, new_stars: int)
signal closed

var ascend_btn: Button
var best_btn: Button
var close_btn: Button
var picker: AscendPicker
var confirm_dialog: AscendConfirm

var _uid: int = -1
var _compact: bool = false
var _safe: Vector4i = Vector4i.ZERO
var _built: bool = false
var _material_uids: Array[int] = []
var _fodder_uids: Array[int] = []
var _material_slots: Array[AscendSlot] = []
var _fodder_slots: Array[AscendSlot] = []
var _last_slot_btn: Button = null

var _safe_pad: MarginContainer
var _card: PanelContainer
var _ribbon: KitRibbon
var _stage_box: HBoxContainer
var _slots_col: VBoxContainer
var _mat_row: HFlowContainer
var _fod_row: HFlowContainer
var _current_card: AscendCard
var _arrow: _GoldArrow
var _preview_card: AscendCard
var _top_banner: Label
var _actions_row: HBoxContainer


func _ready() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	_ensure_built()
	_sync_theme()
	_safe = UiWindow.safe_margins
	_compact = UiWindow.compact
	_apply_layout()
	if not GameData.night_mode_changed.is_connected(_on_night_mode_changed):
		GameData.night_mode_changed.connect(_on_night_mode_changed)
	if not UiWindow.safe_margins_changed.is_connected(_on_safe_margins_changed):
		UiWindow.safe_margins_changed.connect(_on_safe_margins_changed)
	if not resized.is_connected(_apply_layout):
		resized.connect(_apply_layout)


func _exit_tree() -> void:
	if GameData.night_mode_changed.is_connected(_on_night_mode_changed):
		GameData.night_mode_changed.disconnect(_on_night_mode_changed)
	if UiWindow.safe_margins_changed.is_connected(_on_safe_margins_changed):
		UiWindow.safe_margins_changed.disconnect(_on_safe_margins_changed)


func _gui_input(event: InputEvent) -> void:
	if not visible or picker.visible or confirm_dialog.visible:
		return
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			if is_instance_valid(_card) and not _card.get_global_rect().has_point(mb.global_position):
				close_overlay()
				accept_event()


func open_for(uid: int) -> void:
	_ensure_built()
	if GameData.get_by_uid(uid).is_empty():
		return
	_sync_theme()
	_uid = uid
	_material_uids.clear()
	_fodder_uids.clear()
	_last_slot_btn = null
	picker.hide()
	confirm_dialog.hide()
	_refresh()
	_apply_layout()
	visible = true
	_focus_default.call_deferred()


func close_overlay() -> void:
	if not visible:
		return
	picker.hide()
	confirm_dialog.hide()
	visible = false
	closed.emit()


func handle_back() -> bool:
	if not visible:
		return false
	if picker.handle_back():
		_restore_slot_focus()
		return true
	if confirm_dialog.handle_back():
		best_btn.grab_focus()
		return true
	close_overlay()
	return true


func set_compact(on: bool) -> void:
	_compact = on
	_ensure_built()
	_apply_layout()
	if visible:
		_refresh()


func set_safe_margins(margins: Vector4i) -> void:
	_safe = margins
	_ensure_built()
	_apply_layout()


func get_material_slots() -> Array[AscendSlot]:
	var out: Array[AscendSlot] = []
	for s: AscendSlot in _material_slots:
		if s.visible:
			out.append(s)
	return out


func get_fodder_slots() -> Array[AscendSlot]:
	var out: Array[AscendSlot] = []
	for s: AscendSlot in _fodder_slots:
		if s.visible:
			out.append(s)
	return out


func _ensure_built() -> void:
	if _built:
		return
	_built = true

	_safe_pad = MarginContainer.new()
	_safe_pad.name = "SafePad"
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
	_card.name = "AscendCardPanel"
	_card.theme_type_variation = &"CardPanel"
	center.add_child(_card)

	var vb := VBoxContainer.new()
	vb.name = "AscendVBox"
	vb.add_theme_constant_override("separation", 10)
	_card.add_child(vb)

	var hdr := HBoxContainer.new()
	hdr.name = "HeaderRow"
	hdr.add_theme_constant_override("separation", 8)
	hdr.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_child(hdr)

	var lead_sp := Control.new()
	lead_sp.custom_minimum_size = Vector2(48.0, 1.0)
	lead_sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lead_sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hdr.add_child(lead_sp)

	_ribbon = KitRibbon.new()
	_ribbon.name = "TitleRibbon"
	_ribbon.setup("ribbon", "Вознесение питомца", "", 0.36)
	hdr.add_child(_ribbon)

	var trail_sp := Control.new()
	trail_sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	trail_sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hdr.add_child(trail_sp)

	close_btn = Button.new()
	close_btn.name = "CloseBtn"
	close_btn.theme_type_variation = &"IconButton"
	close_btn.icon = UiIcons.get_icon("close")
	close_btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	close_btn.tooltip_text = "Закрыть"
	close_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	close_btn.pressed.connect(close_overlay)
	hdr.add_child(close_btn)

	_stage_box = HBoxContainer.new()
	_stage_box.name = "StageRow"
	_stage_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_stage_box.add_theme_constant_override("separation", 16)
	vb.add_child(_stage_box)

	_slots_col = VBoxContainer.new()
	_slots_col.name = "SlotsCol"
	_slots_col.alignment = BoxContainer.ALIGNMENT_CENTER
	_slots_col.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_slots_col.add_theme_constant_override("separation", 10)
	_stage_box.add_child(_slots_col)

	_mat_row = HFlowContainer.new()
	_mat_row.name = "MaterialSlots"
	_mat_row.alignment = FlowContainer.ALIGNMENT_CENTER
	_mat_row.add_theme_constant_override("h_separation", 8)
	_mat_row.add_theme_constant_override("v_separation", 6)
	_slots_col.add_child(_mat_row)

	_fod_row = HFlowContainer.new()
	_fod_row.name = "FodderSlots"
	_fod_row.alignment = FlowContainer.ALIGNMENT_CENTER
	_fod_row.add_theme_constant_override("h_separation", 8)
	_fod_row.add_theme_constant_override("v_separation", 6)
	_slots_col.add_child(_fod_row)

	_current_card = AscendCard.new()
	_current_card.name = "CurrentCard"
	_stage_box.add_child(_current_card)

	_arrow = _GoldArrow.new()
	_arrow.name = "NextArrow"
	_arrow.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_arrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage_box.add_child(_arrow)

	_preview_card = AscendCard.new()
	_preview_card.name = "PreviewCard"
	_stage_box.add_child(_preview_card)

	_top_banner = Label.new()
	_top_banner.name = "TopStarBanner"
	_top_banner.theme_type_variation = &"GoldLabel"
	_top_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_top_banner.text = "Достигнут предел вознесения"
	_top_banner.visible = false
	vb.add_child(_top_banner)

	_actions_row = HBoxContainer.new()
	_actions_row.name = "ActionsRow"
	_actions_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_actions_row.add_theme_constant_override("separation", 12)
	vb.add_child(_actions_row)

	ascend_btn = Button.new()
	ascend_btn.name = "AscendBtn"
	ascend_btn.theme_type_variation = &"PrimaryButton"
	var st_tex: Texture2D = UiKit.tex("star_full")
	ascend_btn.icon = st_tex if st_tex != null else UiIcons.get_icon("star")
	ascend_btn.text = "Вознести"
	ascend_btn.pressed.connect(_on_ascend_pressed)
	_actions_row.add_child(ascend_btn)

	best_btn = Button.new()
	best_btn.name = "AscendBestBtn"
	best_btn.theme_type_variation = &"Button"
	best_btn.icon = UiIcons.get_icon("crown")
	best_btn.text = "Вознести лучшего"
	best_btn.pressed.connect(_on_best_pressed)
	_actions_row.add_child(best_btn)

	picker = AscendPicker.new()
	picker.name = "AscendPicker"
	picker.candidate_picked.connect(_on_candidate_picked)
	picker.slot_cleared.connect(_on_slot_cleared)
	picker.closed.connect(_restore_slot_focus)
	add_child(picker)

	confirm_dialog = AscendConfirm.new()
	confirm_dialog.name = "AscendConfirm"
	confirm_dialog.confirmed.connect(_on_confirm_accepted)
	confirm_dialog.canceled.connect(func() -> void: best_btn.grab_focus())
	add_child(confirm_dialog)


func _refresh() -> void:
	var p: Dictionary = GameData.get_by_uid(_uid)
	if p.is_empty():
		close_overlay()
		return
	var cost: Dictionary = GameData.ascend_cost(_uid)
	var is_top: bool = cost.is_empty() or not AscendRules.can_gain_star(p)
	_current_card.bind_current(p)
	_slots_col.visible = not is_top
	_arrow.visible = not is_top
	_preview_card.visible = not is_top
	_actions_row.visible = not is_top
	_top_banner.visible = is_top
	if is_top:
		_material_uids.clear()
		_fodder_uids.clear()
		return
	_preview_card.bind_preview(p)
	var mat_need: int = int(cost.get("material", 0))
	var fod_need: int = int(cost.get("fodder", 0))
	_resize_uid_array(_material_uids, mat_need)
	_resize_uid_array(_fodder_uids, fod_need)
	_sync_slot_group(_material_slots, _mat_row, "material", mat_need, _material_uids)
	_sync_slot_group(_fodder_slots, _fod_row, "fodder", fod_need, _fodder_uids)
	_update_buttons()


func _resize_uid_array(arr: Array[int], need: int) -> void:
	var blocked: Array = GameData.ascend_blocked()
	while arr.size() < need:
		arr.append(-1)
	if arr.size() > need:
		arr.resize(need)
	for i: int in range(arr.size()):
		var u: int = arr[i]
		if u >= 0 and (GameData.get_by_uid(u).is_empty() or u in blocked):
			arr[i] = -1


func _sync_slot_group(
	pool: Array[AscendSlot], parent: Container, kind: String, need: int, uids: Array[int]
) -> void:
	while pool.size() < need:
		var slot := AscendSlot.new()
		slot.name = "%sSlot%d" % [kind.capitalize(), pool.size()]
		slot.slot_pressed.connect(_on_slot_pressed)
		slot.remove_requested.connect(_on_slot_cleared)
		parent.add_child(slot)
		pool.append(slot)
	for i: int in range(pool.size()):
		var slot: AscendSlot = pool[i]
		slot.visible = i < need
		if i < need:
			slot.set_compact(_compact)
			var u: int = uids[i]
			var pet: Dictionary = GameData.get_by_uid(u) if u >= 0 else {}
			slot.setup(kind, i, pet)


func _update_buttons() -> void:
	var mat: Array[int] = _picked_uids(_material_uids)
	var fod: Array[int] = _picked_uids(_fodder_uids)
	var valid: bool = GameData.can_ascend(_uid, mat, fod)
	ascend_btn.disabled = not valid
	ascend_btn.tooltip_text = (
		"Поднять питомца на следующую звезду"
		if valid
		else "Заполни все слоты Материала и Корма"
	)
	var auto: Dictionary = GameData.ascend_auto_pick(_uid)
	var can_best: bool = not auto.is_empty()
	best_btn.disabled = not can_best
	best_btn.tooltip_text = (
		"Подобрать самых дешёвых подходящих питомцев и вознести"
		if can_best
		else "Недостаточно подходящих питомцев в коллекции"
	)


func _picked_uids(arr: Array[int]) -> Array[int]:
	var out: Array[int] = []
	for u: int in arr:
		if u >= 0:
			out.append(u)
	return out


func _other_selected_uids(kind: String, idx: int) -> Array[int]:
	var out: Array[int] = []
	for i: int in range(_material_uids.size()):
		if (kind != "material" or i != idx) and _material_uids[i] >= 0:
			out.append(_material_uids[i])
	for i: int in range(_fodder_uids.size()):
		if (kind != "fodder" or i != idx) and _fodder_uids[i] >= 0:
			out.append(_fodder_uids[i])
	return out


func _on_slot_pressed(kind: String, index: int) -> void:
	var pool: Array[AscendSlot] = _material_slots if kind == "material" else _fodder_slots
	if index >= 0 and index < pool.size():
		_last_slot_btn = pool[index].slot_btn
	var cur_arr: Array[int] = _material_uids if kind == "material" else _fodder_uids
	var cur_uid: int = cur_arr[index] if index >= 0 and index < cur_arr.size() else -1
	picker.open_for(_uid, kind, index, cur_uid, _other_selected_uids(kind, index))


func _on_candidate_picked(kind: String, index: int, uid: int) -> void:
	var arr: Array[int] = _material_uids if kind == "material" else _fodder_uids
	if index >= 0 and index < arr.size():
		arr[index] = uid
	_refresh()
	_restore_slot_focus()


func _on_slot_cleared(kind: String, index: int) -> void:
	var arr: Array[int] = _material_uids if kind == "material" else _fodder_uids
	if index >= 0 and index < arr.size():
		arr[index] = -1
	_refresh()
	_restore_slot_focus()


func _on_ascend_pressed() -> void:
	_perform_ascend(_picked_uids(_material_uids), _picked_uids(_fodder_uids))


func _on_best_pressed() -> void:
	var auto: Dictionary = GameData.ascend_auto_pick(_uid)
	if auto.is_empty():
		_update_buttons()
		return
	var mat_arr: Array = auto.get("material", []) as Array
	var fod_arr: Array = auto.get("fodder", []) as Array
	_material_uids.clear()
	for u: Variant in mat_arr:
		_material_uids.append(int(u))
	_fodder_uids.clear()
	for u: Variant in fod_arr:
		_fodder_uids.append(int(u))
	_refresh()
	var mat_pets: Array[Dictionary] = []
	for u: int in _material_uids:
		var mp: Dictionary = GameData.get_by_uid(u)
		if not mp.is_empty():
			mat_pets.append(mp)
	var fod_pets: Array[Dictionary] = []
	for u: int in _fodder_uids:
		var fp: Dictionary = GameData.get_by_uid(u)
		if not fp.is_empty():
			fod_pets.append(fp)
	confirm_dialog.open_for(mat_pets, fod_pets)


func _on_confirm_accepted() -> void:
	_perform_ascend(_picked_uids(_material_uids), _picked_uids(_fodder_uids))


func _perform_ascend(mat: Array[int], fod: Array[int]) -> void:
	if not GameData.can_ascend(_uid, mat, fod):
		_refresh()
		return
	var used_pets: Array = []
	for u: int in mat + fod:
		var up: Dictionary = GameData.get_by_uid(u)
		if not up.is_empty():
			used_pets.append(up)
	var expected_refund: Dictionary = AscendRules.refund_of(used_pets)
	UiFx.reserve_custard_flight(int(expected_refund.get("custard", 0)))
	var res: Dictionary = GameData.ascend(_uid, mat, fod)
	if res.is_empty():
		UiFx.cancel_reserved_custard_flight()
		_refresh()
		return
	_material_uids.clear()
	_fodder_uids.clear()
	var new_stars: int = int(res["stars"])
	var old_cap: int = int(res["cap_before"])
	var new_cap: int = int(res["cap"])
	var p: Dictionary = GameData.get_by_uid(_uid)
	var pet_lvl: int = int(p.get("lvl", 1))
	_refresh()
	var is_top: bool = not AscendRules.can_gain_star(p)
	Sfx.play("reveal_5" if is_top else "reveal_4")
	_current_card.play_ascend_moment(old_cap, new_cap, new_stars - 1, pet_lvl)
	var refund: Dictionary = res.get("refund", {}) as Dictionary
	var origin: Vector2 = _current_card.get_global_rect().get_center()
	if not refund.is_empty():
		UiFx.fly_reward(origin, refund)
	else:
		UiFx.cancel_reserved_custard_flight()
	ascended.emit(_uid, new_stars)
	_focus_default.call_deferred()


func _focus_default() -> void:
	if not visible or picker.visible or confirm_dialog.visible:
		return
	if _slots_col.visible:
		var mats: Array[AscendSlot] = get_material_slots()
		if not mats.is_empty():
			mats[0].slot_btn.grab_focus()
			return
	close_btn.grab_focus()


func _restore_slot_focus() -> void:
	if is_instance_valid(_last_slot_btn) and _last_slot_btn.is_visible_in_tree():
		_last_slot_btn.grab_focus()
	else:
		_focus_default()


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


func _on_safe_margins_changed(m: Vector4i) -> void:
	set_safe_margins(m)


func _apply_layout() -> void:
	if not _built:
		return
	_safe_pad.add_theme_constant_override("margin_left", _safe.x)
	_safe_pad.add_theme_constant_override("margin_top", _safe.y)
	_safe_pad.add_theme_constant_override("margin_right", _safe.z)
	_safe_pad.add_theme_constant_override("margin_bottom", _safe.w)
	var vp_w: float = get_viewport_rect().size.x
	var avail_w: float = (vp_w if vp_w > 0.0 else 1280.0) - float(_safe.x + _safe.z)
	var target_w: float = 824.0 if _compact else 920.0
	_card.custom_minimum_size = Vector2(minf(target_w, maxf(300.0, avail_w - 16.0)), 0.0)
	_ribbon.set_compact(_compact)
	_current_card.set_compact(_compact)
	_preview_card.set_compact(_compact)
	_arrow.custom_minimum_size = Vector2(28.0 if _compact else 44.0, 44.0)
	_stage_box.add_theme_constant_override("separation", 8 if _compact else 16)
	_slots_col.add_theme_constant_override("separation", 6 if _compact else 12)
	for s: AscendSlot in _material_slots:
		s.set_compact(_compact)
	for s: AscendSlot in _fodder_slots:
		s.set_compact(_compact)
	var btn_h: float = float(UiTokens.TOUCH_MIN_COMPACT if _compact else UiTokens.TOUCH_MIN)
	close_btn.custom_minimum_size = Vector2(btn_h, btn_h)
	ascend_btn.custom_minimum_size = Vector2(180.0 if _compact else 210.0, btn_h)
	best_btn.custom_minimum_size = Vector2(196.0 if _compact else 220.0, btn_h)
	picker.set_compact(_compact)
	picker.set_safe_margins(_safe)
	confirm_dialog.set_compact(_compact)
	confirm_dialog.set_safe_margins(_safe)


class _GoldArrow extends Control:
	func _draw() -> void:
		var c: Vector2 = size * 0.5
		var w: float = minf(size.x, 36.0) * 0.44
		var h: float = 12.0
		var shaft_h: float = 5.0
		var glow := Color(1.0, 0.85, 0.35, 0.25)
		draw_circle(c, w * 1.1, glow)
		var pts := PackedVector2Array([
			c + Vector2(-w, -shaft_h),
			c + Vector2(w * 0.15, -shaft_h),
			c + Vector2(w * 0.15, -h),
			c + Vector2(w, 0.0),
			c + Vector2(w * 0.15, h),
			c + Vector2(w * 0.15, shaft_h),
			c + Vector2(-w, shaft_h),
		])
		draw_colored_polygon(pts, Color("#ffe38a"))
		var outline := pts.duplicate()
		outline.append(pts[0])
		draw_polyline(outline, Color("#8a571c"), 2.0, true)
