class_name CreaturePicker
extends PanelContainer
## Modal overlay grid of pooled CreatureCards for selecting a lab parent.
## Uses H's SortFilterBar (persist = false) and CreatureCard.set_disabled_reason.

signal creature_selected(slot: int, uid: int)
signal closed

const CREATURE_CARD_SCENE: PackedScene = preload("res://ui/creature_card.tscn")
const SORT_FILTER_BAR_PATH: String = "res://ui/sort_filter_bar.tscn"

var _slot: int = 0
var _current_uid: int = -1
var _other_uid: int = -1
var _sort_key: String = "rarity"
var _el_filter: int = -1
var _compact: bool = false
var _built: bool = false

var _safe_pad: MarginContainer
var _card: PanelContainer
var _title_lbl: Label
var _count_lbl: Label
var _close_btn: Button
var _filter_host: VBoxContainer
var _sort_filter_bar: Control
var _scroll: ScrollContainer
var _grid: GridContainer
var _empty_lbl: Label
var _cancel_btn: Button
var _card_pool: Array[CreatureCard] = []


func _ready() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	_ensure_ui()
	_apply_theme()
	if not GameData.night_mode_changed.is_connected(_on_night_mode_changed):
		GameData.night_mode_changed.connect(_on_night_mode_changed)
	if not UiWindow.safe_margins_changed.is_connected(_on_safe_margins_changed):
		UiWindow.safe_margins_changed.connect(_on_safe_margins_changed)
	if not resized.is_connected(_on_resized):
		resized.connect(_on_resized)
	_apply_safe_margins(UiWindow.safe_margins)
	_apply_compact()


func _exit_tree() -> void:
	if GameData.night_mode_changed.is_connected(_on_night_mode_changed):
		GameData.night_mode_changed.disconnect(_on_night_mode_changed)
	if UiWindow.safe_margins_changed.is_connected(_on_safe_margins_changed):
		UiWindow.safe_margins_changed.disconnect(_on_safe_margins_changed)


func _gui_input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			if is_instance_valid(_card) and not _card.get_global_rect().has_point(mb.global_position):
				close()
				accept_event()


func open(slot: int, current_uid: int, other_uid: int) -> void:
	_ensure_ui()
	_apply_theme()
	_slot = clampi(slot, 0, 1)
	_current_uid = current_uid
	_other_uid = other_uid
	_title_lbl.text = "Выбор родителя %d" % (_slot + 1)
	_try_mount_sort_filter_bar()
	if is_instance_valid(_sort_filter_bar) and _sort_filter_bar.has_method("set_state"):
		_sort_filter_bar.call("set_state", _sort_key, _el_filter)
	visible = true
	_sync_card_size()
	_rebuild_grid()
	call_deferred("_sync_card_size")


func close() -> void:
	if is_instance_valid(_sort_filter_bar) and _sort_filter_bar.has_method("close_popup"):
		_sort_filter_bar.call("close_popup")
	if not visible:
		return
	visible = false
	closed.emit()


func is_open() -> bool:
	return visible


func handle_back() -> bool:
	if not visible:
		return false
	if is_instance_valid(_sort_filter_bar) and _sort_filter_bar.has_method("handle_back"):
		if bool(_sort_filter_bar.call("handle_back")):
			return true
	close()
	return true


func set_compact(on: bool) -> void:
	if _compact == on:
		return
	_compact = on
	_apply_compact()
	if visible:
		_sync_card_size()
		_update_grid_columns()


func _ensure_ui() -> void:
	if _built:
		return
	_built = true
	theme_type_variation = &"OverlayPanel"

	_safe_pad = MarginContainer.new()
	_safe_pad.name = "SafeArea"
	_safe_pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_safe_pad.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_safe_pad.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(_safe_pad)

	var center := CenterContainer.new()
	center.name = "Center"
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	center.mouse_filter = Control.MOUSE_FILTER_PASS
	_safe_pad.add_child(center)

	_card = PanelContainer.new()
	_card.name = "PickerCard"
	_card.theme_type_variation = &"CardPanel"
	_card.mouse_filter = Control.MOUSE_FILTER_STOP
	center.add_child(_card)

	var vbox := VBoxContainer.new()
	vbox.name = "VBox"
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_theme_constant_override("separation", 10)
	_card.add_child(vbox)

	# Header
	var hdr := HBoxContainer.new()
	hdr.name = "HeaderRow"
	hdr.add_theme_constant_override("separation", 10)
	vbox.add_child(hdr)

	var ic := TextureRect.new()
	ic.name = "HeaderIcon"
	ic.texture = UiIcons.get_icon("tab_lab")
	ic.custom_minimum_size = Vector2(28.0, 28.0)
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hdr.add_child(ic)

	_title_lbl = Label.new()
	_title_lbl.name = "TitleLabel"
	_title_lbl.theme_type_variation = &"TitleLabel"
	_title_lbl.text = "Выбор родителя"
	_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hdr.add_child(_title_lbl)

	_count_lbl = Label.new()
	_count_lbl.name = "CountLabel"
	_count_lbl.theme_type_variation = &"DimLabel"
	_count_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hdr.add_child(_count_lbl)

	_close_btn = Button.new()
	_close_btn.name = "CloseBtn"
	_close_btn.theme_type_variation = &"IconButton"
	_close_btn.icon = UltButton.sized_icon(UiIcons.get_icon("close"), 22)
	_close_btn.tooltip_text = "Закрыть"
	_close_btn.pressed.connect(close)
	hdr.add_child(_close_btn)

	# Sort / Filter host (mounts H's SortFilterBar with persist = false)
	_filter_host = VBoxContainer.new()
	_filter_host.name = "FilterHost"
	_filter_host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.add_child(_filter_host)
	_try_mount_sort_filter_bar()

	# Scrollable grid
	_scroll = ScrollContainer.new()
	_scroll.name = "GridScroll"
	_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vbox.add_child(_scroll)

	var scroll_pad := MarginContainer.new()
	scroll_pad.name = "ScrollPad"
	scroll_pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll_pad.mouse_filter = Control.MOUSE_FILTER_PASS
	scroll_pad.add_theme_constant_override("margin_left", 6)
	scroll_pad.add_theme_constant_override("margin_right", 6)
	scroll_pad.add_theme_constant_override("margin_top", 6)
	scroll_pad.add_theme_constant_override("margin_bottom", 8)
	_scroll.add_child(scroll_pad)

	var scroll_vb := VBoxContainer.new()
	scroll_vb.name = "ScrollContent"
	scroll_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll_vb.mouse_filter = Control.MOUSE_FILTER_PASS
	scroll_vb.add_theme_constant_override("separation", 8)
	scroll_pad.add_child(scroll_vb)

	_grid = GridContainer.new()
	_grid.name = "CardsGrid"
	_grid.columns = 3
	_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_grid.mouse_filter = Control.MOUSE_FILTER_PASS
	_grid.add_theme_constant_override("h_separation", 10)
	_grid.add_theme_constant_override("v_separation", 10)
	scroll_vb.add_child(_grid)

	_empty_lbl = Label.new()
	_empty_lbl.name = "EmptyLabel"
	_empty_lbl.theme_type_variation = &"DimLabel"
	_empty_lbl.text = "Нет персонажей с этой стихией"
	_empty_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_empty_lbl.visible = false
	scroll_vb.add_child(_empty_lbl)

	# Footer
	var footer := HBoxContainer.new()
	footer.name = "FooterRow"
	footer.alignment = BoxContainer.ALIGNMENT_END
	vbox.add_child(footer)

	_cancel_btn = Button.new()
	_cancel_btn.name = "CancelBtn"
	_cancel_btn.text = "Отмена"
	_cancel_btn.pressed.connect(close)
	footer.add_child(_cancel_btn)


func _try_mount_sort_filter_bar() -> void:
	if is_instance_valid(_sort_filter_bar):
		return
	if not ResourceLoader.exists(SORT_FILTER_BAR_PATH):
		return
	var packed: PackedScene = load(SORT_FILTER_BAR_PATH) as PackedScene
	if packed == null:
		return
	var bar: Control = packed.instantiate() as Control
	if bar == null:
		return
	bar.set("persist", false)
	if bar.has_signal("changed"):
		bar.connect("changed", _on_sort_filter_changed)
	_filter_host.add_child(bar)
	_sort_filter_bar = bar
	if _sort_filter_bar.has_method("set_compact"):
		_sort_filter_bar.call("set_compact", _compact)
	if _sort_filter_bar.has_method("set_state"):
		_sort_filter_bar.call("set_state", _sort_key, _el_filter)


func _on_sort_filter_changed(sort_key: String, el_filter: int) -> void:
	_sort_key = sort_key
	_el_filter = el_filter
	if visible:
		_rebuild_grid()


func _rebuild_grid() -> void:
	var list: Array = GameData.sorted_roster(_sort_key, _el_filter)
	var cnt: int = list.size()
	_count_lbl.text = "Всего: %d" % cnt
	_empty_lbl.visible = cnt == 0
	_grid.visible = cnt > 0

	while _card_pool.size() < cnt:
		var card: CreatureCard = CREATURE_CARD_SCENE.instantiate() as CreatureCard
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.card_pressed.connect(_on_card_pressed)
		_grid.add_child(card)
		_card_pool.append(card)

	for i in range(_card_pool.size()):
		var card: CreatureCard = _card_pool[i]
		if i < cnt:
			var p: Dictionary = list[i]
			var uid: int = int(p["uid"])
			card.visible = true
			card.set_compact(_compact)
			card.bind(p)
			card.set_selected(uid == _current_uid)
			if uid == _other_uid:
				if card.has_method("set_disabled_reason"):
					card.call("set_disabled_reason", "Второй родитель")
				else:
					card.disabled = true
					card.tooltip_text = "Второй родитель"
			else:
				if card.has_method("set_disabled_reason"):
					card.call("set_disabled_reason", "")
				else:
					card.disabled = false
		else:
			card.visible = false

	_scroll.scroll_vertical = 0
	_update_grid_columns()


func _on_card_pressed(uid: int) -> void:
	if uid < 0 or uid == _other_uid:
		return
	var picked_slot: int = _slot
	close()
	creature_selected.emit(picked_slot, uid)


func _on_resized() -> void:
	if visible:
		_sync_card_size()
		_update_grid_columns()


func _on_safe_margins_changed(m: Vector4i) -> void:
	_apply_safe_margins(m)


func _apply_safe_margins(m: Vector4i) -> void:
	if not is_instance_valid(_safe_pad):
		return
	_safe_pad.add_theme_constant_override("margin_left", m.x)
	_safe_pad.add_theme_constant_override("margin_top", m.y)
	_safe_pad.add_theme_constant_override("margin_right", m.z)
	_safe_pad.add_theme_constant_override("margin_bottom", m.w)
	if visible:
		_sync_card_size()


func _sync_card_size() -> void:
	if not is_instance_valid(_card):
		return
	var vp: Vector2 = get_viewport_rect().size
	if vp.x <= 0.0 or vp.y <= 0.0:
		return
	var safe: Vector4i = UiWindow.safe_margins
	var avail_w: float = maxf(280.0, vp.x - float(safe.x + safe.z))
	var avail_h: float = maxf(240.0, vp.y - float(safe.y + safe.w))
	var pad_x: float = 24.0 if _compact else 56.0
	var pad_y: float = 20.0 if _compact else 48.0
	var target_w: float = minf(1040.0, maxf(280.0, avail_w - pad_x))
	var target_h: float = minf(700.0, maxf(240.0, avail_h - pad_y))
	_card.custom_minimum_size = Vector2(target_w, target_h)
	_update_grid_columns()


func _update_grid_columns() -> void:
	if not is_instance_valid(_grid) or not is_instance_valid(_card):
		return
	var card_w: float = _card.custom_minimum_size.x
	if _card.size.x > 0.0:
		card_w = _card.size.x
	var inner_w: float = maxf(240.0, card_w - 64.0)
	var min_card_w: float = 246.0 if _compact else 232.0
	var sep: float = 10.0
	var cols: int = maxi(2, int(floor((inner_w + sep) / (min_card_w + sep))))
	cols = mini(cols, 4)
	if _grid.columns != cols:
		_grid.columns = cols


func _apply_theme() -> void:
	var th: Theme = UiWindow.get_theme_for_mode(GameData.night_mode)
	if th != null:
		theme = th


func _on_night_mode_changed(_is_night: bool) -> void:
	_apply_theme()


func _apply_compact() -> void:
	if not _built:
		return
	var btn_h: float = float(UiTokens.TOUCH_MIN_COMPACT if _compact else UiTokens.TOUCH_MIN)
	_close_btn.custom_minimum_size = Vector2(btn_h, btn_h)
	_cancel_btn.custom_minimum_size = Vector2(140.0, btn_h)
	_title_lbl.theme_type_variation = &"SubtitleLabel" if _compact else &"TitleLabel"
	if is_instance_valid(_sort_filter_bar) and _sort_filter_bar.has_method("set_compact"):
		_sort_filter_bar.call("set_compact", _compact)
	for card: CreatureCard in _card_pool:
		card.set_compact(_compact)
