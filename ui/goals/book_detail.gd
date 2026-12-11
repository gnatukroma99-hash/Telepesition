class_name GoalsBookDetail
extends PanelContainer
## Species detail modal for Пузипедия: shows species name, portrait/art (or silhouette),
## element icons & names, best tier or «Ещё не найден», «Где найти» (summon & Поход boss),
## and «Есть в Супердоме: N». Responsive for 1280x820, 1600x720 phone, and 853x546 compact.

var close_button: Button
var title_label: Label
var status_label: Label
var where_label: Label
var owned_label: Label

var _safe_pad: MarginContainer
var _card: PanelContainer
var _ribbon: CampaignRibbon
var _body_flow: BoxContainer
var _crown: TextureRect
var _portrait_frame: PanelContainer
var _portrait_kit: NinePatchRect
var _portrait: TextureRect
var _el_row: HBoxContainer
var _el1_icon: TextureRect
var _el1_lbl: Label
var _el2_sep: Label
var _el2_icon: TextureRect
var _el2_lbl: Label
var _source: Control
var _compact: bool = false


func _ready() -> void:
	theme_type_variation = &"OverlayPanel"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_ui()
	if not GameData.night_mode_changed.is_connected(_sync_theme):
		GameData.night_mode_changed.connect(_sync_theme)
	if not UiWindow.safe_margins_changed.is_connected(_apply_safe_margins):
		UiWindow.safe_margins_changed.connect(_apply_safe_margins)
	if not UiWindow.compact_changed.is_connected(_set_compact):
		UiWindow.compact_changed.connect(_set_compact)
	resized.connect(_fit_card)
	_apply_safe_margins(UiWindow.safe_margins)
	_set_compact(UiWindow.compact)
	_sync_theme(GameData.night_mode)
	hide()


func _exit_tree() -> void:
	if GameData.night_mode_changed.is_connected(_sync_theme):
		GameData.night_mode_changed.disconnect(_sync_theme)
	if UiWindow.safe_margins_changed.is_connected(_apply_safe_margins):
		UiWindow.safe_margins_changed.disconnect(_apply_safe_margins)
	if UiWindow.compact_changed.is_connected(_set_compact):
		UiWindow.compact_changed.disconnect(_set_compact)


func _gui_input(event: InputEvent) -> void:
	if not visible:
		return
	var tapped: bool = false
	var pos: Vector2 = Vector2.ZERO
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			tapped = true
			pos = mb.global_position
	elif event is InputEventScreenTouch:
		var st: InputEventScreenTouch = event
		if st.pressed:
			tapped = true
			pos = st.position
	if tapped and is_instance_valid(_card) and not _card.get_global_rect().has_point(pos):
		close()
		accept_event()


func open_cell(cell: BookCell) -> void:
	_source = cell
	_sync_theme(GameData.night_mode)
	_set_compact(UiWindow.compact)

	var entry_id: String = cell.entry_id
	var is_sup: bool = cell.is_supreme_species
	var found: bool = cell.discovered
	var tier: int = cell.best_tier
	var e: Array[int] = SpeciesInfo.elements_of(entry_id)

	_card.theme_type_variation = &"CardPanelR4" if is_sup else &"CardPanel"
	_crown.visible = is_sup
	var sp_name: String = SpeciesInfo.species_name(entry_id, maxi(0, tier))
	title_label.text = sp_name
	title_label.theme_type_variation = &"GoldLabel" if is_sup else &"TitleLabel"
	if is_instance_valid(_ribbon):
		_ribbon.set_tone("gold" if is_sup or found else "slate")
		_ribbon.set_text(sp_name)
	if is_instance_valid(_portrait_kit):
		var kp: String = cell.kit_frame_piece()
		var fresh: NinePatchRect = UiKit.nine(kp, 0.22)
		_portrait_kit.texture = fresh.texture
		_portrait_kit.patch_margin_left = fresh.patch_margin_left
		_portrait_kit.patch_margin_top = fresh.patch_margin_top
		_portrait_kit.patch_margin_right = fresh.patch_margin_right
		_portrait_kit.patch_margin_bottom = fresh.patch_margin_bottom
		fresh.free()
		_portrait_kit.modulate = Color.WHITE if found else Color(0.68, 0.65, 0.78, 0.78)

	_el1_icon.texture = UiIcons.element(e[0])
	_el1_lbl.text = str(GameData.ELEMENTS[e[0]]["n"])
	var has_two: bool = e[1] != e[0]
	_el2_sep.visible = has_two
	_el2_icon.visible = has_two
	_el2_lbl.visible = has_two
	if has_two:
		_el2_icon.texture = UiIcons.element(e[1])
		_el2_lbl.text = str(GameData.ELEMENTS[e[1]]["n"])

	_bind_portrait(cell)
	_bind_status(is_sup, found, tier)

	var lines: Array[String] = SpeciesInfo.where_to_find(entry_id)
	where_label.text = "\n".join(lines)
	var owned: int = SpeciesInfo.owned_count(entry_id)
	owned_label.text = "Есть в Супердоме: %s" % CurrencyRow.format_amount(owned)
	owned_label.theme_type_variation = &"SuccessLabel" if owned > 0 else &"DimLabel"

	_fit_card()
	show()
	close_button.grab_focus()


func close() -> void:
	hide()
	if is_instance_valid(_source) and _source.is_visible_in_tree():
		_source.grab_focus()


func _bind_portrait(cell: BookCell) -> void:
	var is_sup: bool = cell.is_supreme_species
	_portrait_frame.theme_type_variation = (
		&"CardPanelR4" if is_sup
		else (&"InnerPanel" if not cell.discovered else &"CardPanelR2")
	)
	if is_sup and cell.discovered:
		var art: Texture2D = SpeciesInfo.supreme_art(cell.supreme_key)
		if art != null:
			_portrait.material = null
			_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
			_portrait.texture = art
			return
	_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_portrait.texture = cell.portrait.texture
	_portrait.material = cell.portrait.material
	var sample: Dictionary = (
		BookSamples.supreme_creature(cell.supreme_key) if is_sup
		else BookSamples.creature(cell.combo_key, maxi(0, cell.best_tier), false)
	)
	Portraits.bind_portrait(_portrait, sample, 128)


func _bind_status(is_sup: bool, found: bool, tier: int) -> void:
	if not found:
		status_label.text = "Ещё не найден"
		status_label.theme_type_variation = &"DimLabel"
	elif is_sup:
		status_label.text = "Высшая лега · Открыта"
		status_label.theme_type_variation = &"GoldLabel"
	elif tier <= 0:
		status_label.text = "Основатель"
		status_label.theme_type_variation = &"SuccessLabel"
	else:
		status_label.text = "Ступень %s" % BookSamples.ROMAN[clampi(tier, 1, 4)]
		status_label.theme_type_variation = &"GoldLabel"


func _build_ui() -> void:
	_safe_pad = MarginContainer.new()
	_safe_pad.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_safe_pad.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(_safe_pad)

	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_PASS
	_safe_pad.add_child(center)

	_card = GoalsUi.panel(center, &"CardPanel")
	_card.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var root_col: VBoxContainer = GoalsUi.column(_card, 10)

	var title_row: HBoxContainer = GoalsUi.row(root_col, 8)
	title_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_crown = GoalsUi.icon(title_row, UiIcons.get_icon("crown"), 26.0)
	_crown.visible = false
	_ribbon = CampaignRibbon.new()
	_ribbon.set_piece("plate_winged")
	title_row.add_child(_ribbon)
	title_label = GoalsUi.label(title_row, "", &"TitleLabel")
	title_label.visible = false

	_body_flow = BoxContainer.new()
	_body_flow.vertical = true
	_body_flow.add_theme_constant_override("separation", 12)
	root_col.add_child(_body_flow)

	var visual_col: VBoxContainer = GoalsUi.column(_body_flow, 8)
	visual_col.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	visual_col.alignment = BoxContainer.ALIGNMENT_CENTER

	_portrait_frame = PanelContainer.new()
	_portrait_frame.theme_type_variation = &"InnerPanel"
	_portrait_frame.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	visual_col.add_child(_portrait_frame)

	var port_stack := Control.new()
	port_stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	port_stack.custom_minimum_size = Vector2(124.0, 124.0)
	_portrait_frame.add_child(port_stack)

	_portrait = GoalsUi.icon(port_stack, null, 0.0)
	_portrait.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_portrait.offset_left = 8.0
	_portrait.offset_top = 8.0
	_portrait.offset_right = -8.0
	_portrait.offset_bottom = -8.0

	_portrait_kit = UiKit.nine("frame_common", 0.22)
	_portrait_kit.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	port_stack.add_child(_portrait_kit)

	_el_row = GoalsUi.row(visual_col, 6)
	_el_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_el1_icon = GoalsUi.icon(_el_row, null, 24.0)
	_el1_lbl = GoalsUi.label(_el_row, "", &"ChipLabel")
	_el2_sep = GoalsUi.label(_el_row, "·", &"DimLabel")
	_el2_icon = GoalsUi.icon(_el_row, null, 24.0)
	_el2_lbl = GoalsUi.label(_el_row, "", &"ChipLabel")

	var info_col: VBoxContainer = GoalsUi.column(_body_flow, 8)
	info_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info_col.alignment = BoxContainer.ALIGNMENT_CENTER

	status_label = GoalsUi.label(info_col, "", &"GoldLabel")
	status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	var where_panel: PanelContainer = GoalsUi.panel(info_col, &"InnerPanel")
	var where_col: VBoxContainer = GoalsUi.column(where_panel, 4)
	var where_hdr: Label = GoalsUi.label(where_col, "Где найти", &"SubtitleLabel")
	where_hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	where_label = GoalsUi.label(where_col, "", &"ChipLabel")
	where_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	where_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

	owned_label = GoalsUi.label(info_col, "Есть в Супердоме: 0", &"DimLabel")
	owned_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	close_button = GoalsUi.button(root_col, "Понятно", &"PrimaryButton")
	close_button.custom_minimum_size.y = 52.0
	close_button.pressed.connect(close)


func _set_compact(on: bool) -> void:
	_compact = on
	if not is_instance_valid(_body_flow):
		return
	if is_instance_valid(_ribbon):
		_ribbon.set_compact(on)
	_body_flow.vertical = not on
	var px: float = 104.0 if on else 132.0
	if is_instance_valid(_portrait) and _portrait.get_parent() is Control:
		(_portrait.get_parent() as Control).custom_minimum_size = Vector2(px, px)
	close_button.custom_minimum_size.y = 56.0 if on else 50.0
	_fit_card()


func _apply_safe_margins(m: Vector4i) -> void:
	if not is_instance_valid(_safe_pad):
		return
	_safe_pad.add_theme_constant_override("margin_left", m.x)
	_safe_pad.add_theme_constant_override("margin_top", m.y)
	_safe_pad.add_theme_constant_override("margin_right", m.z)
	_safe_pad.add_theme_constant_override("margin_bottom", m.w)
	_fit_card()


func _fit_card() -> void:
	if not is_instance_valid(_card):
		return
	var m: Vector4i = UiWindow.safe_margins
	var avail_w: float = maxf(300.0, get_viewport_rect().size.x - float(m.x + m.z) - 32.0)
	var target_w: float = 620.0 if _compact else 460.0
	_card.custom_minimum_size.x = minf(avail_w, target_w)


func _sync_theme(is_night: bool) -> void:
	var th: Theme = UiWindow.get_theme_for_mode(is_night)
	if th != null:
		theme = th
