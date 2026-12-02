class_name SortFilterBar
extends PanelContainer
## Sort (Редкость / Уровень / Новые) + element filter bar (Все + 10 elements; popup in compact).
## Set persist = true on Супердом to sync with Settings "home_sort" / "home_filter".

signal changed(sort_key: String, el_filter: int)

const SORT_DEFS: Array[Array] = [
	["rarity", "Редкость"],
	["level", "Уровень"],
	["new", "Новые"],
]

@export var persist: bool = false:
	set(value):
		if persist == value:
			return
		persist = value
		if is_node_ready():
			_sync_settings_binding()

var _sort_key: String = "new"
var _el_filter: int = -1
var _compact: bool = false
var _built: bool = false
var _writing_settings: bool = false

var _sort_btns: Dictionary = {}
var _filter_row: HFlowContainer
var _filter_all_btn: Button
var _filter_el_btns: Array[Button] = []
var _compact_filter_btn: Button

var _popup_layer: CanvasLayer
var _popup_overlay: PanelContainer
var _popup_safe_pad: MarginContainer
var _popup_card: PanelContainer
var _popup_close_btn: Button
var _popup_all_btn: Button
var _popup_el_btns: Array[Button] = []


func _ready() -> void:
	_ensure_built()
	_sync_popup_theme()
	_sync_settings_binding()
	_apply_compact_state()
	_sync_visuals()
	if not GameData.night_mode_changed.is_connected(_on_night_mode_changed):
		GameData.night_mode_changed.connect(_on_night_mode_changed)
	if not UiWindow.safe_margins_changed.is_connected(_on_safe_margins_changed):
		UiWindow.safe_margins_changed.connect(_on_safe_margins_changed)
	_apply_popup_safe_margins(UiWindow.safe_margins)


func _exit_tree() -> void:
	if Settings.changed.is_connected(_on_settings_changed):
		Settings.changed.disconnect(_on_settings_changed)
	if GameData.night_mode_changed.is_connected(_on_night_mode_changed):
		GameData.night_mode_changed.disconnect(_on_night_mode_changed)
	if UiWindow.safe_margins_changed.is_connected(_on_safe_margins_changed):
		UiWindow.safe_margins_changed.disconnect(_on_safe_margins_changed)


func get_sort_key() -> String:
	return _sort_key


func get_el_filter() -> int:
	return _el_filter


func set_state(sort_key: String, el_filter: int) -> void:
	_ensure_built()
	_sort_key = _normalize_sort(sort_key)
	_el_filter = _normalize_filter(el_filter)
	_sync_visuals()


func set_compact(on: bool) -> void:
	_compact = on
	_ensure_built()
	if not _compact and is_popup_open():
		close_popup()
	_apply_compact_state()
	_sync_visuals()


func is_popup_open() -> bool:
	return is_instance_valid(_popup_overlay) and _popup_overlay.visible


func open_popup() -> void:
	_ensure_built()
	_sync_popup_theme()
	_apply_popup_safe_margins(UiWindow.safe_margins)
	_sync_visuals()
	_popup_overlay.visible = true


func _sync_popup_theme() -> void:
	if not is_instance_valid(_popup_overlay):
		return
	var th: Theme = null
	var tree: SceneTree = get_tree()
	if tree != null and tree.root != null and tree.root.theme != null:
		th = tree.root.theme
	else:
		th = UiWindow.get_theme_for_mode(GameData.night_mode)
	if th != null:
		_popup_overlay.theme = th


func _on_night_mode_changed(_is_night: bool) -> void:
	_sync_popup_theme()


func _on_safe_margins_changed(m: Vector4i) -> void:
	_apply_popup_safe_margins(m)


func _apply_popup_safe_margins(m: Vector4i) -> void:
	if is_instance_valid(_popup_safe_pad):
		_popup_safe_pad.add_theme_constant_override("margin_left", m.x)
		_popup_safe_pad.add_theme_constant_override("margin_top", m.y)
		_popup_safe_pad.add_theme_constant_override("margin_right", m.z)
		_popup_safe_pad.add_theme_constant_override("margin_bottom", m.w)
	if is_instance_valid(_popup_card):
		var vp_w: float = get_viewport_rect().size.x
		if vp_w > 0.0:
			var safe_w: float = maxf(280.0, vp_w - float(m.x + m.z))
			_popup_card.custom_minimum_size = Vector2(
				minf(520.0, maxf(280.0, safe_w - 24.0)), 0.0
			)


func close_popup() -> void:
	if is_instance_valid(_popup_overlay):
		_popup_overlay.visible = false


func handle_back() -> bool:
	if is_popup_open():
		close_popup()
		return true
	return false


func _normalize_sort(key: String) -> String:
	if key in GameData.SORT_KEYS:
		return key
	return "new"


func _normalize_filter(el: int) -> int:
	if el >= 0 and el < GameData.ELEMENTS.size():
		return el
	return -1


func _sync_settings_binding() -> void:
	if persist:
		if not Settings.changed.is_connected(_on_settings_changed):
			Settings.changed.connect(_on_settings_changed)
		_sort_key = _normalize_sort(str(Settings.get_value("home_sort", "new")))
		_el_filter = _normalize_filter(int(Settings.get_value("home_filter", -1)))
		_sync_visuals()
	else:
		if Settings.changed.is_connected(_on_settings_changed):
			Settings.changed.disconnect(_on_settings_changed)


func _on_settings_changed(key: String) -> void:
	if not persist or _writing_settings:
		return
	if key != "home_sort" and key != "home_filter":
		return
	var next_sort: String = _normalize_sort(str(Settings.get_value("home_sort", "new")))
	var next_filter: int = _normalize_filter(int(Settings.get_value("home_filter", -1)))
	if next_sort == _sort_key and next_filter == _el_filter:
		return
	_sort_key = next_sort
	_el_filter = next_filter
	_sync_visuals()
	changed.emit(_sort_key, _el_filter)


func _ensure_built() -> void:
	if _built:
		return
	_built = true
	mouse_filter = Control.MOUSE_FILTER_PASS

	var root_box := VBoxContainer.new()
	root_box.name = "RootBox"
	root_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root_box.add_theme_constant_override("separation", UiTokens.SP_1)
	add_child(root_box)

	var sort_row := HFlowContainer.new()
	sort_row.name = "SortRow"
	sort_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sort_row.add_theme_constant_override("h_separation", UiTokens.SP_1)
	sort_row.add_theme_constant_override("v_separation", UiTokens.SP_1)
	root_box.add_child(sort_row)

	var sort_icon := TextureRect.new()
	sort_icon.name = "SortIcon"
	sort_icon.custom_minimum_size = Vector2(22.0, 22.0)
	sort_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sort_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sort_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	sort_icon.texture = UiIcons.get_icon("sort")
	sort_row.add_child(sort_icon)

	for pair: Array in SORT_DEFS:
		var skey: String = str(pair[0])
		var slabel: String = str(pair[1])
		var btn := Button.new()
		btn.name = "SortBtn_" + skey
		btn.theme_type_variation = &"SegmentButton"
		btn.toggle_mode = true
		btn.mouse_filter = Control.MOUSE_FILTER_PASS
		btn.text = slabel
		btn.tooltip_text = "Сортировать: " + slabel
		btn.pressed.connect(_on_sort_pressed.bind(skey))
		sort_row.add_child(btn)
		_sort_btns[skey] = btn

	_compact_filter_btn = Button.new()
	_compact_filter_btn.name = "CompactFilterBtn"
	_compact_filter_btn.theme_type_variation = &"ChipButton"
	_compact_filter_btn.mouse_filter = Control.MOUSE_FILTER_PASS
	_compact_filter_btn.visible = false
	_compact_filter_btn.pressed.connect(open_popup)
	sort_row.add_child(_compact_filter_btn)

	_filter_row = HFlowContainer.new()
	_filter_row.name = "FilterRow"
	_filter_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_filter_row.add_theme_constant_override("h_separation", 6)
	_filter_row.add_theme_constant_override("v_separation", 6)
	root_box.add_child(_filter_row)

	var filt_icon := TextureRect.new()
	filt_icon.name = "FilterIcon"
	filt_icon.custom_minimum_size = Vector2(22.0, 22.0)
	filt_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	filt_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	filt_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	filt_icon.texture = UiIcons.get_icon("filter")
	_filter_row.add_child(filt_icon)

	_filter_all_btn = Button.new()
	_filter_all_btn.name = "FilterAllBtn"
	_filter_all_btn.theme_type_variation = &"ChipButton"
	_filter_all_btn.toggle_mode = true
	_filter_all_btn.mouse_filter = Control.MOUSE_FILTER_PASS
	_filter_all_btn.text = "Все"
	_filter_all_btn.tooltip_text = "Показать все стихии"
	_filter_all_btn.pressed.connect(_on_filter_selected.bind(-1))
	_filter_row.add_child(_filter_all_btn)

	_filter_el_btns.clear()
	for el_i in range(GameData.ELEMENTS.size()):
		var el_cfg: Dictionary = GameData.ELEMENTS[el_i]
		var el_name: String = str(el_cfg["n"])
		var btn := Button.new()
		btn.name = "FilterEl_%d" % el_i
		btn.theme_type_variation = &"ChipButton"
		btn.toggle_mode = true
		btn.mouse_filter = Control.MOUSE_FILTER_PASS
		btn.icon = UiIcons.element(el_i)
		btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		btn.tooltip_text = "Стихия: " + el_name
		btn.pressed.connect(_on_filter_selected.bind(el_i))
		_filter_row.add_child(btn)
		_filter_el_btns.append(btn)

	_build_compact_popup()


func _build_compact_popup() -> void:
	_popup_layer = CanvasLayer.new()
	_popup_layer.name = "FilterPopupLayer"
	_popup_layer.layer = 25
	add_child(_popup_layer)

	_popup_overlay = PanelContainer.new()
	_popup_overlay.name = "FilterPopupOverlay"
	_popup_overlay.visible = false
	_popup_overlay.theme_type_variation = &"OverlayPanel"
	_popup_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_popup_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_popup_overlay.gui_input.connect(_on_popup_overlay_input)
	_popup_layer.add_child(_popup_overlay)

	_popup_safe_pad = MarginContainer.new()
	_popup_safe_pad.name = "SafeArea"
	_popup_safe_pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_popup_safe_pad.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_popup_safe_pad.mouse_filter = Control.MOUSE_FILTER_PASS
	_popup_overlay.add_child(_popup_safe_pad)

	var center := CenterContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	center.mouse_filter = Control.MOUSE_FILTER_PASS
	_popup_safe_pad.add_child(center)

	_popup_card = PanelContainer.new()
	_popup_card.name = "FilterPopupCard"
	_popup_card.theme_type_variation = &"CardPanel"
	_popup_card.custom_minimum_size = Vector2(520.0, 0.0)
	center.add_child(_popup_card)

	var card_vb := VBoxContainer.new()
	card_vb.add_theme_constant_override("separation", 12)
	_popup_card.add_child(card_vb)

	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", UiTokens.SP_1)
	card_vb.add_child(hdr)

	var hdr_icon := TextureRect.new()
	hdr_icon.custom_minimum_size = Vector2(24.0, 24.0)
	hdr_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hdr_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	hdr_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	hdr_icon.texture = UiIcons.get_icon("filter")
	hdr.add_child(hdr_icon)

	var hdr_title := Label.new()
	hdr_title.theme_type_variation = &"SubtitleLabel"
	hdr_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr_title.text = "Фильтр по стихии"
	hdr.add_child(hdr_title)

	_popup_close_btn = Button.new()
	_popup_close_btn.name = "PopupCloseBtn"
	_popup_close_btn.theme_type_variation = &"IconButton"
	_popup_close_btn.icon = UiIcons.get_icon("close")
	_popup_close_btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_popup_close_btn.tooltip_text = "Закрыть"
	_popup_close_btn.pressed.connect(close_popup)
	hdr.add_child(_popup_close_btn)

	var grid := GridContainer.new()
	grid.name = "ElementsGrid"
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", UiTokens.SP_1)
	grid.add_theme_constant_override("v_separation", UiTokens.SP_1)
	card_vb.add_child(grid)

	_popup_all_btn = Button.new()
	_popup_all_btn.name = "PopupAllBtn"
	_popup_all_btn.theme_type_variation = &"ChipButton"
	_popup_all_btn.toggle_mode = true
	_popup_all_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_popup_all_btn.text = "Все"
	_popup_all_btn.pressed.connect(_on_popup_filter_selected.bind(-1))
	grid.add_child(_popup_all_btn)

	_popup_el_btns.clear()
	for el_i in range(GameData.ELEMENTS.size()):
		var el_cfg: Dictionary = GameData.ELEMENTS[el_i]
		var btn := Button.new()
		btn.name = "PopupEl_%d" % el_i
		btn.theme_type_variation = &"ChipButton"
		btn.toggle_mode = true
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.icon = UiIcons.element(el_i)
		btn.text = str(el_cfg["n"])
		btn.pressed.connect(_on_popup_filter_selected.bind(el_i))
		grid.add_child(btn)
		_popup_el_btns.append(btn)


func _apply_compact_state() -> void:
	var btn_h: float = float(UiTokens.TOUCH_MIN_COMPACT if _compact else UiTokens.TOUCH_MIN)
	for skey in _sort_btns:
		var btn: Button = _sort_btns[skey] as Button
		btn.custom_minimum_size = Vector2(btn_h, btn_h)
	_filter_row.visible = not _compact
	_compact_filter_btn.visible = _compact
	_compact_filter_btn.custom_minimum_size = Vector2(btn_h, btn_h)
	_filter_all_btn.custom_minimum_size = Vector2(64.0, btn_h)
	for btn in _filter_el_btns:
		btn.custom_minimum_size = Vector2(btn_h, btn_h)
	_popup_close_btn.custom_minimum_size = Vector2(btn_h, btn_h)
	_popup_all_btn.custom_minimum_size = Vector2(140.0, btn_h)
	for btn in _popup_el_btns:
		btn.custom_minimum_size = Vector2(140.0, btn_h)


func _sync_visuals() -> void:
	if not _built:
		return
	for skey in _sort_btns:
		var btn: Button = _sort_btns[skey] as Button
		btn.set_pressed_no_signal(str(skey) == _sort_key)
	_filter_all_btn.set_pressed_no_signal(_el_filter < 0)
	_popup_all_btn.set_pressed_no_signal(_el_filter < 0)
	for i in range(_filter_el_btns.size()):
		var active: bool = i == _el_filter
		_filter_el_btns[i].set_pressed_no_signal(active)
		_popup_el_btns[i].set_pressed_no_signal(active)
	if _el_filter >= 0 and _el_filter < GameData.ELEMENTS.size():
		var el_name: String = str(GameData.ELEMENTS[_el_filter]["n"])
		_compact_filter_btn.icon = UiIcons.element(_el_filter)
		_compact_filter_btn.text = el_name
		_compact_filter_btn.tooltip_text = "Фильтр: " + el_name
	else:
		_compact_filter_btn.icon = UiIcons.get_icon("filter")
		_compact_filter_btn.text = "Все стихии"
		_compact_filter_btn.tooltip_text = "Фильтр по стихии"


func _commit_state(new_sort: String, new_filter: int) -> void:
	var norm_sort: String = _normalize_sort(new_sort)
	var norm_filter: int = _normalize_filter(new_filter)
	var did_change: bool = norm_sort != _sort_key or norm_filter != _el_filter
	_sort_key = norm_sort
	_el_filter = norm_filter
	_sync_visuals()
	if not did_change:
		return
	if persist:
		_writing_settings = true
		Settings.set_value("home_sort", _sort_key)
		Settings.set_value("home_filter", _el_filter)
		_writing_settings = false
	changed.emit(_sort_key, _el_filter)


func _on_sort_pressed(skey: String) -> void:
	_commit_state(skey, _el_filter)


func _on_filter_selected(el_i: int) -> void:
	var next_el: int = -1 if (el_i >= 0 and el_i == _el_filter) else el_i
	_commit_state(_sort_key, next_el)


func _on_popup_filter_selected(el_i: int) -> void:
	_commit_state(_sort_key, el_i)
	close_popup()


func _on_popup_overlay_input(event: InputEvent) -> void:
	if not is_popup_open():
		return
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			if not _popup_card.get_global_rect().has_point(mb.global_position):
				close_popup()
				_popup_overlay.accept_event()
