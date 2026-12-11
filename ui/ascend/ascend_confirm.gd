class_name AscendConfirm
extends PanelContainer
## Confirmation dialog for «Вознести лучшего»: lists pets that go and resources returned.

signal confirmed
signal canceled

const PORTRAIT_PX: int = 128

var confirm_btn: Button
var cancel_btn: Button

var _compact: bool = false
var _safe: Vector4i = Vector4i.ZERO
var _safe_pad: MarginContainer
var _card: PanelContainer
var _pets_row: HFlowContainer
var _refund_lbl: Label
var _close_btn: Button
var _entry_pool: Array[PanelContainer] = []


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
				close_confirm()
				accept_event()


func open_for(mat_pets: Array[Dictionary], fod_pets: Array[Dictionary]) -> void:
	var all_entries: Array[Dictionary] = []
	var all_pets: Array = []
	for p: Dictionary in mat_pets:
		all_entries.append({"pet": p, "role": "Материал"})
		all_pets.append(p)
	for p: Dictionary in fod_pets:
		all_entries.append({"pet": p, "role": "Корм"})
		all_pets.append(p)
	_bind_entries(all_entries)
	var refund: Dictionary = AscendRules.refund_of(all_pets)
	var txt: String = HeroPanel.format_refund(refund)
	_refund_lbl.text = txt + "." if not txt.is_empty() else ""
	_refund_lbl.visible = not txt.is_empty()
	_apply_layout()
	visible = true
	confirm_btn.grab_focus.call_deferred()


func close_confirm() -> void:
	if not visible:
		return
	visible = false
	canceled.emit()


func handle_back() -> bool:
	if not visible:
		return false
	close_confirm()
	return true


func set_compact(on: bool) -> void:
	_compact = on
	if is_node_ready():
		_apply_layout()


func set_safe_margins(margins: Vector4i) -> void:
	_safe = margins
	if is_node_ready():
		_apply_layout()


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
	_card.name = "ConfirmCard"
	_card.theme_type_variation = &"CardPanelR4"
	center.add_child(_card)

	var vb := VBoxContainer.new()
	vb.name = "ConfirmVBox"
	vb.add_theme_constant_override("separation", 12)
	_card.add_child(vb)

	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 8)
	vb.add_child(hdr)

	var title := Label.new()
	title.theme_type_variation = &"SubtitleLabel"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.text = "Подтвердить вознесение"
	hdr.add_child(title)

	_close_btn = Button.new()
	_close_btn.name = "ConfirmCloseBtn"
	_close_btn.theme_type_variation = &"IconButton"
	_close_btn.icon = UiIcons.get_icon("close")
	_close_btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_close_btn.tooltip_text = "Отмена"
	_close_btn.pressed.connect(close_confirm)
	hdr.add_child(_close_btn)

	var sub := Label.new()
	sub.theme_type_variation = &"DimLabel"
	sub.text = "На вознесение уйдут выбранные питомцы:"
	vb.add_child(sub)

	_pets_row = HFlowContainer.new()
	_pets_row.name = "PetsRow"
	_pets_row.add_theme_constant_override("h_separation", 10)
	_pets_row.add_theme_constant_override("v_separation", 8)
	vb.add_child(_pets_row)

	_refund_lbl = Label.new()
	_refund_lbl.name = "RefundLabel"
	_refund_lbl.theme_type_variation = &"GoldLabel"
	_refund_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(_refund_lbl)

	var actions := HBoxContainer.new()
	actions.alignment = BoxContainer.ALIGNMENT_END
	actions.add_theme_constant_override("separation", 10)
	vb.add_child(actions)

	cancel_btn = Button.new()
	cancel_btn.name = "CancelBtn"
	cancel_btn.theme_type_variation = &"GhostButton"
	cancel_btn.text = "Отмена"
	cancel_btn.pressed.connect(close_confirm)
	actions.add_child(cancel_btn)

	confirm_btn = Button.new()
	confirm_btn.name = "ConfirmBtn"
	confirm_btn.theme_type_variation = &"PrimaryButton"
	var st_tex: Texture2D = UiKit.tex("star_full")
	confirm_btn.icon = st_tex if st_tex != null else UiIcons.get_icon("star")
	confirm_btn.text = "Вознести"
	confirm_btn.pressed.connect(_on_confirm_pressed)
	actions.add_child(confirm_btn)


func _bind_entries(entries: Array[Dictionary]) -> void:
	while _entry_pool.size() < entries.size():
		var chip := PanelContainer.new()
		chip.theme_type_variation = &"InnerPanel"
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		chip.add_child(row)
		var portrait := TextureRect.new()
		portrait.custom_minimum_size = Vector2(48.0, 48.0)
		portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		row.add_child(portrait)
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 2)
		row.add_child(col)
		var nm := Label.new()
		nm.theme_type_variation = &"ChipLabel"
		col.add_child(nm)
		var meta := Label.new()
		meta.theme_type_variation = &"DimLabel"
		col.add_child(meta)
		_pets_row.add_child(chip)
		_entry_pool.append(chip)
	for i: int in range(_entry_pool.size()):
		var chip: PanelContainer = _entry_pool[i]
		chip.visible = i < entries.size()
		if i >= entries.size():
			continue
		var entry: Dictionary = entries[i]
		var p: Dictionary = entry["pet"] as Dictionary
		var rar: int = AfkRules.rarity_of(p)
		var row: HBoxContainer = chip.get_child(0) as HBoxContainer
		var portrait: TextureRect = row.get_child(0) as TextureRect
		var col: VBoxContainer = row.get_child(1) as VBoxContainer
		var nm: Label = col.get_child(0) as Label
		var meta: Label = col.get_child(1) as Label
		Portraits.bind_portrait(portrait, p, PORTRAIT_PX)
		nm.theme_type_variation = StringName("NameLabelR%d" % rar)
		nm.text = GameData.display_name(p)
		meta.text = "%s · Ур. %d" % [str(entry["role"]), int(p.get("lvl", 1))]


func _apply_layout() -> void:
	if not is_instance_valid(_card):
		return
	_safe_pad.add_theme_constant_override("margin_left", _safe.x)
	_safe_pad.add_theme_constant_override("margin_top", _safe.y)
	_safe_pad.add_theme_constant_override("margin_right", _safe.z)
	_safe_pad.add_theme_constant_override("margin_bottom", _safe.w)
	var vp_w: float = get_viewport_rect().size.x
	var avail_w: float = (vp_w if vp_w > 0.0 else 1280.0) - float(_safe.x + _safe.z)
	var card_w: float = minf(520.0 if _compact else 580.0, maxf(300.0, avail_w - 24.0))
	_card.custom_minimum_size = Vector2(card_w, 0.0)
	var btn_h: float = float(UiTokens.TOUCH_MIN_COMPACT if _compact else UiTokens.TOUCH_MIN)
	_close_btn.custom_minimum_size = Vector2(btn_h, btn_h)
	cancel_btn.custom_minimum_size = Vector2(124.0, btn_h)
	confirm_btn.custom_minimum_size = Vector2(168.0, btn_h)


func _on_confirm_pressed() -> void:
	visible = false
	confirmed.emit()
