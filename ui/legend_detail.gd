class_name LegendDetail
extends PanelContainer
## Modal detail overlay for a Supreme Legend: large art (holo when owned) or ONE shared
## CreatureView in model mode, bio, mega passive (effect + vulnerability), signature ult,
## recipe progress (0..IV tier track + has_lo/has_hi element chips), and Lab/Practice actions.

signal closed
signal recipe_pressed(sup_key: String)
signal practice_pressed(sup_key: String)
signal mode_toggle_requested(art_mode: bool)

const ICON_CHIP_SCENE: PackedScene = preload("res://ui/icon_chip.tscn")
const ROMAN: Array[String] = ["0", "I", "II", "III", "IV"]
const MAX_CARD_W_NORMAL: float = 960.0
const MAX_CARD_W_COMPACT: float = 820.0
const SHOWCASE_NORMAL: float = 312.0
const SHOWCASE_COMPACT: float = 208.0

var _sup_key: String = ""
var _art_mode: bool = true
var _compact: bool = false
var _owned: bool = false
var _holo_mat: ShaderMaterial = null
var _ult_base_col: Color = Color("#f472b6")
var _has_ult: bool = false
var _creature_view: CreatureView = null
var _art_card: ArtCard
var _has_art: bool = false
var _shown_model_key: String = ""
var _status_chip: IconChip = null
var _tier_panels: Array[PanelContainer] = []
var _tier_labels: Array[Label] = []
var _safe_pad: MarginContainer = null

@onready var _center: CenterContainer = $Center
@onready var _card: PanelContainer = $Center/Card
@onready var _vbox: VBoxContainer = $Center/Card/VBox
@onready var _header_row: HBoxContainer = $Center/Card/VBox/HeaderRow
@onready var _actions_row: HBoxContainer = $Center/Card/VBox/ActionsRow
@onready var _status_icon: TextureRect = $Center/Card/VBox/HeaderRow/StatusIcon
@onready var _name_lbl: Label = $Center/Card/VBox/HeaderRow/NameLabel
@onready var _stars: RarityStars = $Center/Card/VBox/HeaderRow/Stars
@onready var _status_chip_host: HBoxContainer = $Center/Card/VBox/HeaderRow/StatusChipHost
@onready var _close_btn: Button = $Center/Card/VBox/HeaderRow/CloseBtn
@onready var _body_row: HBoxContainer = $Center/Card/VBox/BodyRow
@onready var _showcase: PanelContainer = $Center/Card/VBox/BodyRow/LeftCol/Showcase
@onready var _holder: Control = $Center/Card/VBox/BodyRow/LeftCol/Showcase/Holder
@onready var _mode_pad: MarginContainer = (
	$Center/Card/VBox/BodyRow/LeftCol/Showcase/Holder/ModeTogglePad
)
@onready var _mode_btn: Button = (
	$Center/Card/VBox/BodyRow/LeftCol/Showcase/Holder/ModeTogglePad/ModeToggleBtn
)
@onready var _elements_row: HBoxContainer = $Center/Card/VBox/BodyRow/LeftCol/ElementsRow
@onready var _right_scroll: ScrollContainer = $Center/Card/VBox/BodyRow/RightScroll
@onready var _bio_lbl: Label = $Center/Card/VBox/BodyRow/RightScroll/InfoVBox/BioLabel
@onready var _mega_panel: PanelContainer = (
	$Center/Card/VBox/BodyRow/RightScroll/InfoVBox/MegaPanel
)
@onready var _mega_icon: TextureRect = (
	$Center/Card/VBox/BodyRow/RightScroll/InfoVBox/MegaPanel/MegaVBox/MegaTitleRow/MegaIcon
)
@onready var _mega_name_lbl: Label = (
	$Center/Card/VBox/BodyRow/RightScroll/InfoVBox/MegaPanel/MegaVBox/MegaTitleRow/MegaNameLabel
)
@onready var _mega_effect_lbl: Label = (
	$Center/Card/VBox/BodyRow/RightScroll/InfoVBox/MegaPanel/MegaVBox/MegaEffectLabel
)
@onready var _weak_icon: TextureRect = (
	$Center/Card/VBox/BodyRow/RightScroll/InfoVBox/MegaPanel/MegaVBox/MegaWeakRow/WeakIcon
)
@onready var _mega_weak_lbl: Label = (
	$Center/Card/VBox/BodyRow/RightScroll/InfoVBox/MegaPanel/MegaVBox/MegaWeakRow/MegaWeakLabel
)
@onready var _ult_panel: PanelContainer = $Center/Card/VBox/BodyRow/RightScroll/InfoVBox/UltPanel
@onready var _ult_icon: TextureRect = (
	$Center/Card/VBox/BodyRow/RightScroll/InfoVBox/UltPanel/UltRow/UltIcon
)
@onready var _ult_name_lbl: Label = (
	$Center/Card/VBox/BodyRow/RightScroll/InfoVBox/UltPanel/UltRow/UltVBox/UltNameLabel
)
@onready var _ult_desc_lbl: Label = (
	$Center/Card/VBox/BodyRow/RightScroll/InfoVBox/UltPanel/UltRow/UltVBox/UltDescLabel
)
@onready var _muts_flow: HFlowContainer = (
	$Center/Card/VBox/BodyRow/RightScroll/InfoVBox/MutsFlow
)
@onready var _recipe_icon: TextureRect = (
	$Center/Card/VBox/BodyRow/RightScroll/InfoVBox/RecipePanel/RecipeVBox/RecipeTitleRow/RecipeIcon
)
@onready var _recipe_formula_lbl: Label = (
	$Center/Card/VBox/BodyRow/RightScroll/InfoVBox/RecipePanel/RecipeVBox/RecipeFormulaLabel
)
@onready var _el_chips_flow: HFlowContainer = (
	$Center/Card/VBox/BodyRow/RightScroll/InfoVBox/RecipePanel/RecipeVBox/ElChipsFlow
)
@onready var _tier_track: HBoxContainer = (
	$Center/Card/VBox/BodyRow/RightScroll/InfoVBox/RecipePanel/RecipeVBox/TierTrack
)
@onready var _progress_hint_lbl: Label = (
	$Center/Card/VBox/BodyRow/RightScroll/InfoVBox/RecipePanel/RecipeVBox/ProgressHintLabel
)
@onready var _recipe_btn: Button = $Center/Card/VBox/ActionsRow/RecipeBtn
@onready var _practice_btn: Button = $Center/Card/VBox/ActionsRow/PracticeBtn


func _ready() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	_card.mouse_filter = Control.MOUSE_FILTER_STOP
	_mount_safe_area()
	_art_card = ArtCard.replace_slot(_holder.get_node("ArtRect") as TextureRect)
	# Keep the model toggle off the printed elements, crown and name.
	var header: Node = _close_btn.get_parent()
	_mode_btn.reparent(header, false)
	header.move_child(_mode_btn, _close_btn.get_index())
	_mode_pad.hide()
	_mega_panel.mouse_filter = Control.MOUSE_FILTER_PASS
	_ult_panel.mouse_filter = Control.MOUSE_FILTER_PASS
	var rec_panel: Control = _recipe_formula_lbl.get_parent().get_parent() as Control
	if is_instance_valid(rec_panel):
		rec_panel.mouse_filter = Control.MOUSE_FILTER_PASS
	_sync_theme()
	_close_btn.icon = UltButton.sized_icon(UiIcons.get_icon("close"), 22)
	_mega_icon.texture = UiIcons.get_icon("crown")
	_weak_icon.texture = UiIcons.get_icon("warning")
	_ult_icon.texture = UiIcons.get_icon("ult")
	_recipe_icon.texture = UiIcons.get_icon("recipe")
	_recipe_btn.icon = UltButton.sized_icon(UiIcons.get_icon("recipe"), 22)
	_practice_btn.icon = UltButton.sized_icon(UiIcons.get_icon("swords"), 22)
	_stars.set_star_size(18)
	_stars.set_rarity(5)
	_build_tier_track()

	_close_btn.pressed.connect(close)
	_mode_btn.pressed.connect(_on_mode_btn_pressed)
	_recipe_btn.pressed.connect(_on_recipe_pressed)
	_practice_btn.pressed.connect(_on_practice_pressed)
	if not resized.is_connected(_update_layout_bounds):
		resized.connect(_update_layout_bounds)
	if not GameData.night_mode_changed.is_connected(_on_night_mode_changed):
		GameData.night_mode_changed.connect(_on_night_mode_changed)
	if not UiWindow.safe_margins_changed.is_connected(_on_safe_margins_changed):
		UiWindow.safe_margins_changed.connect(_on_safe_margins_changed)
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


func open_legend(sup_key: String, holo: ShaderMaterial, art_mode: bool) -> void:
	if not GameData.SUPREME_LEGENDS.has(sup_key):
		return
	_sup_key = sup_key
	_holo_mat = holo
	_art_mode = art_mode
	_sync_theme()
	visible = true
	refresh()
	_right_scroll.scroll_vertical = 0
	call_deferred("_update_layout_bounds")


func close() -> void:
	if not visible:
		return
	visible = false
	if is_instance_valid(_creature_view):
		_creature_view.visible = false
	closed.emit()


func handle_back() -> bool:
	if not visible:
		return false
	close()
	return true


func set_art_mode(art_mode: bool) -> void:
	if _art_mode == art_mode:
		return
	_art_mode = art_mode
	if visible and _sup_key != "":
		_apply_showcase_mode()


func set_compact(on: bool) -> void:
	if _compact == on:
		return
	_compact = on
	_apply_compact()
	call_deferred("_update_layout_bounds")


func get_sup_key() -> String:
	return _sup_key


func refresh() -> void:
	if _sup_key == "" or not GameData.SUPREME_LEGENDS.has(_sup_key):
		return
	_sync_theme()
	var demo: Dictionary = GameData.make_supreme_demo(_sup_key)
	var prog: Dictionary = GameData.legend_progress(_sup_key)
	_owned = bool(prog.get("owned", false))

	_bind_header(demo)
	_bind_showcase(demo)
	_bind_elements(demo)
	_bind_bio_and_mega(demo)
	_bind_ult()
	_bind_mutations(demo)
	_bind_recipe_progress(demo, prog)
	_bind_actions()
	_apply_showcase_mode()


func _bind_header(demo: Dictionary) -> void:
	_card.theme_type_variation = &"CardPanelR5" if _owned else &"CardPanel"
	_status_icon.texture = UiIcons.get_icon("crown" if _owned else "lock")
	_name_lbl.theme_type_variation = &"NameLabelR5" if _owned else &"TitleLabel"
	_name_lbl.text = str(demo.get("name", _sup_key))
	_stars.modulate = Color.WHITE if _owned else Color(1.0, 1.0, 1.0, 0.50)

	if _status_chip == null:
		_status_chip = ICON_CHIP_SCENE.instantiate() as IconChip
		_status_chip.set_icon_size(18)
		_status_chip_host.add_child(_status_chip)
	if _owned:
		_status_chip.setup(
			UiIcons.get_icon("crown"),
			"Есть" if _compact else "В коллекции",
			"Эта Высшая легенда уже в твоём Супердоме",
			&"RarityPlateR5"
		)
	else:
		_status_chip.setup(
			UiIcons.get_icon("lock"),
			"Закрыта" if _compact else "Не получена",
			"Выведи эту легенду в Лаборатории",
			&"ChipPanel"
		)


func _bind_showcase(demo: Dictionary) -> void:
	var tex: Texture2D = ArtCard.load_art(str(demo.get("art", "")))
	_has_art = tex != null
	_art_card.bind(demo, tex, not _owned, _holo_mat)


func _ensure_creature_view() -> void:
	if is_instance_valid(_creature_view):
		return
	_creature_view = CreatureView.new()
	_creature_view.name = "LegendModelView"
	_creature_view.set_anchors_preset(Control.PRESET_FULL_RECT)
	_creature_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_holder.add_child(_creature_view)
	_holder.move_child(_creature_view, 0)


func _apply_showcase_mode() -> void:
	var showing_art: bool = _art_mode and _has_art
	_art_card.visible = showing_art
	_showcase.self_modulate.a = 0.0 if showing_art else 1.0
	_mode_btn.visible = _has_art
	if not showing_art and visible and _sup_key != "":
		_ensure_creature_view()
		if _shown_model_key != _sup_key:
			_shown_model_key = _sup_key
			_creature_view.show_creature(GameData.make_supreme_demo(_sup_key), 1.0)
	if is_instance_valid(_creature_view):
		_creature_view.visible = visible and not showing_art
	_mode_btn.icon = UltButton.sized_icon(
		UiIcons.get_icon("model" if showing_art else "art"), 22
	)
	_mode_btn.tooltip_text = "Показать персонажа" if showing_art else "Показать карточку"


func _bind_elements(demo: Dictionary) -> void:
	for c in _elements_row.get_children():
		_elements_row.remove_child(c)
		c.queue_free()
	var e1: int = int(demo.get("e1", 0))
	var e2: int = int(demo.get("e2", e1))
	var els: Array[int] = [e1]
	if e2 != e1:
		els.append(e2)
	for el_i: int in els:
		var chip: IconChip = ICON_CHIP_SCENE.instantiate() as IconChip
		var eid: String = UiTokens.element_id(el_i)
		var ename: String = str(GameData.ELEMENTS[el_i]["n"])
		chip.set_icon_size(18)
		chip.set_clickable(true)
		chip.setup(
			UiIcons.element(el_i), ename, "Стихия: " + ename,
			StringName("ElementChip_" + eid)
		)
		_elements_row.add_child(chip)


func _bind_bio_and_mega(demo: Dictionary) -> void:
	_bio_lbl.text = str(demo.get("bio", ""))
	var ps: Dictionary = demo.get("pass", {})
	var mega_id: String = str(ps.get("m", ""))
	var mega: Dictionary = GameData.get_pass_mega(mega_id) if mega_id != "" else {}
	_mega_panel.visible = not mega.is_empty()
	if not mega.is_empty():
		_mega_name_lbl.text = "Мега-пассивка: %s" % str(mega["n"])
		_mega_effect_lbl.text = str(mega["d"])
		var wk: String = str(mega["wk"]).strip_edges()
		_mega_weak_lbl.text = wk if wk.begins_with("Уязвимость") else ("Уязвимость: " + wk)


func _bind_ult() -> void:
	var ult_cfg: Dictionary = GameData.ULTS.get(_sup_key, {})
	_has_ult = not ult_cfg.is_empty()
	_ult_panel.visible = _has_ult
	if _has_ult:
		_ult_base_col = Color(str(ult_cfg.get("col", "#f472b6")))
		_ult_name_lbl.text = "Ульта: %s" % str(ult_cfg["n"])
		_ult_desc_lbl.text = str(ult_cfg["d"])
		_apply_ult_color()


func _bind_mutations(demo: Dictionary) -> void:
	for c in _muts_flow.get_children():
		_muts_flow.remove_child(c)
		c.queue_free()
	var muts: Array = demo.get("muts", [])
	_muts_flow.visible = not muts.is_empty()
	for mid_v in muts:
		var md: Dictionary = GameData.get_mut(str(mid_v))
		if md.is_empty():
			continue
		var chip: IconChip = ICON_CHIP_SCENE.instantiate() as IconChip
		chip.set_icon_size(18)
		chip.set_clickable(true)
		chip.setup(
			UiIcons.get_icon("mutation"),
			str(md["n"]),
			"%s: %s" % [str(md["n"]), str(md["d"])],
			&"ChipPanel"
		)
		_muts_flow.add_child(chip)


func _build_tier_track() -> void:
	for i in range(ROMAN.size()):
		var cell := PanelContainer.new()
		cell.name = "Tier%d" % i
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cell.mouse_filter = Control.MOUSE_FILTER_PASS
		cell.theme_type_variation = &"InnerPanel"
		var lbl := Label.new()
		lbl.name = "Label"
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		lbl.theme_type_variation = &"DimLabel"
		lbl.text = ROMAN[i]
		cell.add_child(lbl)
		_tier_track.add_child(cell)
		_tier_panels.append(cell)
		_tier_labels.append(lbl)


func _bind_recipe_progress(demo: Dictionary, prog: Dictionary) -> void:
	_recipe_formula_lbl.text = str(demo.get("recipe", ""))

	for c in _el_chips_flow.get_children():
		_el_chips_flow.remove_child(c)
		c.queue_free()
	var e_lo: int = int(prog.get("e_lo", 0))
	var e_hi: int = int(prog.get("e_hi", 0))
	var has_lo: bool = bool(prog.get("has_lo", false))
	var has_hi: bool = bool(prog.get("has_hi", false))
	_add_element_readiness_chip(e_lo, has_lo)
	_add_element_readiness_chip(e_hi, has_hi)

	var best_tier: int = int(prog.get("best_tier", -1))
	var need_tier: int = int(prog.get("need_tier", 4))
	for i in range(_tier_panels.size()):
		var panel: PanelContainer = _tier_panels[i]
		var lbl: Label = _tier_labels[i]
		var reached: bool = _owned or i <= best_tier
		if reached:
			panel.theme_type_variation = (
				&"RarityPlateR5" if (_owned and i == need_tier) else &"TurnPlayerChip"
			)
			lbl.theme_type_variation = &"ChipLabel"
			panel.tooltip_text = "Ступень %s — есть" % ROMAN[i]
		elif i == best_tier + 1 and has_lo and has_hi:
			panel.theme_type_variation = &"ChipPanel"
			lbl.theme_type_variation = &"ChipLabel"
			panel.tooltip_text = "Следующая цель: ступень %s" % ROMAN[i]
		else:
			panel.theme_type_variation = &"InnerPanel"
			lbl.theme_type_variation = &"DimLabel"
			panel.tooltip_text = "Ступень %s — пока нет" % ROMAN[i]

	if _owned:
		_progress_hint_lbl.theme_type_variation = &"SuccessLabel"
		_progress_hint_lbl.text = "Эта Высшая легенда уже есть в твоей коллекции."
	elif best_tier >= need_tier:
		_progress_hint_lbl.theme_type_variation = &"SuccessLabel"
		_progress_hint_lbl.text = (
			"Есть гибрид IV ступени! Скрещивай с мутагеном для шанса на Высшую легенду."
		)
	elif best_tier >= 0:
		var t_idx: int = clampi(best_tier, 0, ROMAN.size() - 1)
		_progress_hint_lbl.theme_type_variation = &"ChipLabel"
		_progress_hint_lbl.text = (
			"Лучший гибрид нужных стихий: %s ступень из IV." % ROMAN[t_idx]
		)
	elif has_lo and has_hi:
		_progress_hint_lbl.theme_type_variation = &"ChipLabel"
		_progress_hint_lbl.text = (
			"Обе стихии есть — подставь рецепт и выведи первый гибрид в Лаборатории."
		)
	else:
		var n_lo: String = str(GameData.ELEMENTS[e_lo]["n"])
		var n_hi: String = str(GameData.ELEMENTS[e_hi]["n"])
		_progress_hint_lbl.theme_type_variation = &"WarningLabel"
		_progress_hint_lbl.text = (
			"Нужны питомцы со стихиями «%s» и «%s», чтобы подставить рецепт." % [n_lo, n_hi]
		)


func _add_element_readiness_chip(el_idx: int, has_el: bool) -> void:
	if el_idx < 0 or el_idx >= GameData.ELEMENTS.size():
		return
	var ename: String = str(GameData.ELEMENTS[el_idx]["n"])
	var chip: IconChip = ICON_CHIP_SCENE.instantiate() as IconChip
	chip.set_icon_size(18)
	chip.set_clickable(true)
	var status: String = "есть" if has_el else "нет"
	var tip: String = (
		"Стихия «%s» есть у питомца в Супердоме" % ename if has_el
		else "В Супердоме пока нет питомца со стихией «%s»" % ename
	)
	chip.setup(
		UiIcons.element(el_idx),
		"%s: %s" % [ename, status],
		tip,
		&"TurnPlayerChip" if has_el else &"ChipPanel"
	)
	_el_chips_flow.add_child(chip)


func _bind_actions() -> void:
	var parents: Array = GameData.recipe_parents(_sup_key)
	var can_apply: bool = parents.size() >= 2
	_recipe_btn.disabled = not can_apply
	_recipe_btn.tooltip_text = (
		"Выбрать лучшую пару родителей и перейти в Лабораторию" if can_apply
		else "Недостаточно питомцев с нужными стихиями для этого рецепта"
	)
	_practice_btn.tooltip_text = "Сыграть тренировочный бой за эту легенду (без наград и опыта)"


func _apply_ult_color() -> void:
	if not _has_ult or not is_instance_valid(_ult_name_lbl):
		return
	var col: Color = (
		_ult_base_col.lightened(0.32) if GameData.night_mode
		else _ult_base_col.darkened(0.32)
	)
	_ult_name_lbl.add_theme_color_override("font_color", col)


func _sync_theme() -> void:
	theme = UiWindow.get_theme_for_mode(GameData.night_mode)


func _on_night_mode_changed(_is_night: bool) -> void:
	_sync_theme()
	_apply_ult_color()


func _apply_compact() -> void:
	if not is_node_ready():
		return
	var btn_h: float = float(UiTokens.TOUCH_MIN_COMPACT if _compact else UiTokens.TOUCH_MIN)
	_close_btn.custom_minimum_size = Vector2(btn_h, btn_h)
	_mode_btn.custom_minimum_size = Vector2(btn_h, btn_h)
	_art_card.set_compact(_compact)
	_recipe_btn.custom_minimum_size = Vector2(0.0, btn_h)
	_practice_btn.custom_minimum_size = Vector2(0.0, btn_h)
	_practice_btn.text = (
		"Тренировочный бой" if _compact else "Тренировочный бой (без наград)"
	)
	var sh_sz: float = SHOWCASE_COMPACT if _compact else SHOWCASE_NORMAL
	_showcase.custom_minimum_size = Vector2(sh_sz, sh_sz)
	_vbox.add_theme_constant_override("separation", 8 if _compact else 14)
	_body_row.add_theme_constant_override("separation", 12 if _compact else 16)
	if visible and _sup_key != "":
		_bind_header(GameData.make_supreme_demo(_sup_key))


func _mount_safe_area() -> void:
	if is_instance_valid(_safe_pad) or not is_instance_valid(_center):
		return
	_safe_pad = MarginContainer.new()
	_safe_pad.name = "SafeArea"
	_safe_pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_safe_pad.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_safe_pad.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(_safe_pad)
	_center.reparent(_safe_pad, false)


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
		_update_layout_bounds()


func _update_layout_bounds() -> void:
	if not is_node_ready() or not visible:
		return
	var vp_sz: Vector2 = get_viewport_rect().size
	if vp_sz.x <= 0.0 or vp_sz.y <= 0.0:
		return
	var safe: Vector4i = UiWindow.safe_margins
	var safe_w: float = maxf(280.0, vp_sz.x - float(safe.x + safe.z))
	var safe_h: float = maxf(240.0, vp_sz.y - float(safe.y + safe.w))
	var margin_x: float = 20.0 if _compact else 48.0
	var margin_y: float = 16.0 if _compact else 40.0
	var max_w: float = MAX_CARD_W_COMPACT if _compact else MAX_CARD_W_NORMAL
	var card_w: float = minf(max_w, maxf(280.0, safe_w - margin_x))
	var max_h: float = maxf(240.0, safe_h - margin_y)
	_card.custom_minimum_size = Vector2(card_w, 0.0)
	var chrome_h: float = (
		_card.get_theme_stylebox(&"panel").get_minimum_size().y
		+ _header_row.get_combined_minimum_size().y + _actions_row.get_combined_minimum_size().y
		+ 2.0 * float(_vbox.get_theme_constant(&"separation"))
	)
	chrome_h = maxf(chrome_h + 6.0, 172.0 if _compact else 168.0)
	var body_h: float = maxf(160.0, max_h - chrome_h)
	var sh_cap: float = SHOWCASE_COMPACT if _compact else SHOWCASE_NORMAL
	var sh_w_cap: float = maxf(132.0, card_w * 0.32) if _compact else sh_cap
	var sh_sz: float = clampf(minf(minf(sh_cap, sh_w_cap), body_h - 48.0), 132.0, sh_cap)
	_showcase.custom_minimum_size = Vector2(sh_sz, sh_sz)
	_right_scroll.custom_minimum_size = Vector2(0.0, body_h)


func _on_mode_btn_pressed() -> void:
	var next_art: bool = not _art_mode
	set_art_mode(next_art)
	mode_toggle_requested.emit(next_art)


func _on_recipe_pressed() -> void:
	if _sup_key == "":
		return
	var k: String = _sup_key
	close()
	recipe_pressed.emit(k)


func _on_practice_pressed() -> void:
	if _sup_key == "":
		return
	var k: String = _sup_key
	close()
	practice_pressed.emit(k)
