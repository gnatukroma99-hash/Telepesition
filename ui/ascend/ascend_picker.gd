class_name AscendPicker
extends PanelContainer
## Modal candidate picker for R08 Ascension slots (Material / Fodder).

signal candidate_picked(kind: String, index: int, uid: int)
signal slot_cleared(kind: String, index: int)
signal closed

const CREATURE_CARD_SCENE: PackedScene = preload("res://ui/creature_card.tscn")

var _target_uid: int = -1
var _kind: String = "material"
var _slot_index: int = 0
var _current_uid: int = -1
var _other_uids: Array[int] = []
var _compact: bool = false
var _safe: Vector4i = Vector4i.ZERO
var _card_pool: Array[CreatureCard] = []

var _safe_pad: MarginContainer
var _card: PanelContainer
var _title_lbl: Label
var _req_lbl: Label
var _clear_btn: Button
var _close_btn: Button
var _hint_lbl: Label
var _scroll: ScrollContainer
var _grid: GridContainer
var _empty_box: PanelContainer
var _empty_lbl: Label


func _ready() -> void:
	visible = false
	theme_type_variation = &"OverlayPanel"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build_ui()
	_apply_layout()
	resized.connect(_apply_layout)


func _gui_input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			if is_instance_valid(_card) and not _card.get_global_rect().has_point(mb.global_position):
				close_picker()
				accept_event()


func open_for(
	target_uid: int, kind: String, slot_index: int, current_uid: int, other_uids: Array[int]
) -> void:
	_target_uid = target_uid
	_kind = kind
	_slot_index = slot_index
	_current_uid = current_uid
	_other_uids = other_uids.duplicate()
	_refresh()
	_apply_layout()
	visible = true
	_focus_first.call_deferred()


func close_picker() -> void:
	if not visible:
		return
	visible = false
	closed.emit()


func handle_back() -> bool:
	if not visible:
		return false
	close_picker()
	return true


func set_compact(on: bool) -> void:
	_compact = on
	if is_node_ready():
		_apply_layout()
		if visible:
			_refresh()


func set_safe_margins(margins: Vector4i) -> void:
	_safe = margins
	if is_node_ready():
		_apply_layout()


func get_visible_cards() -> Array[CreatureCard]:
	var out: Array[CreatureCard] = []
	for card: CreatureCard in _card_pool:
		if card.visible:
			out.append(card)
	return out


func _build_ui() -> void:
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
	_card.name = "PickerCard"
	_card.theme_type_variation = &"CardPanel"
	center.add_child(_card)

	var vb := VBoxContainer.new()
	vb.name = "PickerVBox"
	vb.add_theme_constant_override("separation", 10)
	_card.add_child(vb)

	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 8)
	vb.add_child(hdr)

	var titles := VBoxContainer.new()
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	titles.add_theme_constant_override("separation", 2)
	hdr.add_child(titles)

	_title_lbl = Label.new()
	_title_lbl.name = "PickerTitle"
	_title_lbl.theme_type_variation = &"SubtitleLabel"
	titles.add_child(_title_lbl)

	_req_lbl = Label.new()
	_req_lbl.name = "PickerReq"
	_req_lbl.theme_type_variation = &"DimLabel"
	_req_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	titles.add_child(_req_lbl)

	_clear_btn = Button.new()
	_clear_btn.name = "ClearSlotBtn"
	_clear_btn.theme_type_variation = &"GhostButton"
	_clear_btn.text = "Снять выбор"
	_clear_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_clear_btn.pressed.connect(_on_clear_pressed)
	hdr.add_child(_clear_btn)

	_close_btn = Button.new()
	_close_btn.name = "PickerCloseBtn"
	_close_btn.theme_type_variation = &"IconButton"
	_close_btn.icon = UiIcons.get_icon("close")
	_close_btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_close_btn.tooltip_text = "Закрыть"
	_close_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_close_btn.pressed.connect(close_picker)
	hdr.add_child(_close_btn)

	_hint_lbl = Label.new()
	_hint_lbl.name = "BlockedHint"
	_hint_lbl.theme_type_variation = &"DimLabel"
	_hint_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint_lbl.text = "Питомцы из команды и избранного не участвуют в вознесении."
	vb.add_child(_hint_lbl)

	_empty_box = PanelContainer.new()
	_empty_box.name = "EmptyBox"
	_empty_box.theme_type_variation = &"InnerPanel"
	_empty_box.visible = false
	vb.add_child(_empty_box)

	_empty_lbl = Label.new()
	_empty_lbl.name = "EmptyLabel"
	_empty_lbl.theme_type_variation = &"ChipLabel"
	_empty_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_empty_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_empty_box.add_child(_empty_lbl)

	_scroll = ScrollContainer.new()
	_scroll.name = "PickerScroll"
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(_scroll)

	_grid = GridContainer.new()
	_grid.name = "CandidatesGrid"
	_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_grid.add_theme_constant_override("h_separation", 10)
	_grid.add_theme_constant_override("v_separation", 10)
	_grid.columns = 3
	_scroll.add_child(_grid)


func _refresh() -> void:
	var target: Dictionary = GameData.get_by_uid(_target_uid)
	if target.is_empty():
		close_picker()
		return
	var is_mat: bool = _kind == "material"
	_title_lbl.text = "Выбор: Материал" if is_mat else "Выбор: Корм"
	var rar_min: int = AscendRules.fodder_min_rarity(target)
	var rar_name: String = str(GameData.RARITIES.get(rar_min, GameData.RARITIES[1])["n"])
	if is_mat:
		var t_rar: int = AfkRules.rarity_of(target)
		var t_rar_n: String = str(GameData.RARITIES.get(t_rar, GameData.RARITIES[1])["n"])
		_req_lbl.text = "Того же вида, редкость не выше «%s»" % t_rar_n
	else:
		_req_lbl.text = "Редкость «%s» или выше" % rar_name
	_clear_btn.visible = _current_uid >= 0

	var cands_dict: Dictionary = GameData.ascend_candidates(_target_uid)
	var list: Array = cands_dict.get(_kind, []) as Array
	var empty: bool = list.is_empty()
	_empty_box.visible = empty
	_scroll.visible = not empty
	if empty:
		_empty_lbl.text = (
			"Нужен питомец того же вида"
			if is_mat
			else "Нужен питомец редкости «%s» или выше" % rar_name
		)
	while _card_pool.size() < list.size():
		var card: CreatureCard = CREATURE_CARD_SCENE.instantiate() as CreatureCard
		card.card_pressed.connect(_on_card_pressed)
		_grid.add_child(card)
		_card_pool.append(card)
	for i: int in range(_card_pool.size()):
		var card: CreatureCard = _card_pool[i]
		if i < list.size():
			var p: Dictionary = list[i]
			var p_uid: int = int(p["uid"])
			card.visible = true
			card.set_compact(_compact)
			card.bind(p)
			if p_uid in _other_uids:
				card.set_disabled_reason("Выбран в другом слоте")
				card.set_selected(false)
			else:
				card.set_disabled_reason("")
				card.set_selected(p_uid == _current_uid)
		else:
			card.visible = false
			card.uid = -1
			card.set_disabled_reason("")
			card.set_selected(false)
	_scroll.scroll_vertical = 0


func _apply_layout() -> void:
	if not is_instance_valid(_card):
		return
	_safe_pad.add_theme_constant_override("margin_left", _safe.x)
	_safe_pad.add_theme_constant_override("margin_top", _safe.y)
	_safe_pad.add_theme_constant_override("margin_right", _safe.z)
	_safe_pad.add_theme_constant_override("margin_bottom", _safe.w)
	var vp: Vector2 = get_viewport_rect().size
	var avail_w: float = (vp.x if vp.x > 0.0 else 1280.0) - float(_safe.x + _safe.z)
	var avail_h: float = (vp.y if vp.y > 0.0 else 820.0) - float(_safe.y + _safe.w)
	var card_w: float = minf(760.0 if _compact else 900.0, maxf(300.0, avail_w - 24.0))
	var card_h: float = minf(420.0 if _compact else 560.0, maxf(260.0, avail_h - 24.0))
	_card.custom_minimum_size = Vector2(card_w, card_h)
	var btn_h: float = float(UiTokens.TOUCH_MIN_COMPACT if _compact else UiTokens.TOUCH_MIN)
	_close_btn.custom_minimum_size = Vector2(btn_h, btn_h)
	_clear_btn.custom_minimum_size = Vector2(132.0, btn_h)
	_grid.columns = 3 if (not _compact and card_w >= 760.0) else 2


func _focus_first() -> void:
	if not visible:
		return
	for card: CreatureCard in _card_pool:
		if card.visible and not card.disabled:
			card.grab_focus()
			return
	if _clear_btn.visible:
		_clear_btn.grab_focus()
	else:
		_close_btn.grab_focus()


func _on_card_pressed(uid: int) -> void:
	if uid < 0 or uid in _other_uids:
		return
	visible = false
	candidate_picked.emit(_kind, _slot_index, uid)


func _on_clear_pressed() -> void:
	visible = false
	slot_cleared.emit(_kind, _slot_index)
